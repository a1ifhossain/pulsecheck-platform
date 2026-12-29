# Runbook

What to do when an alert fires. Each alert links to its section here.

Set up `kubectl` first:

```bash
export KUBECONFIG="$PWD/terraform/local/kubeconfig"
```

## PulseCheckTargetDown

**Meaning:** no replica has reached the target for at least one minute.

1. See the reason. The `error` field tells you which kind of failure it is:

   ```bash
   curl -s http://localhost:8088/api/v1/status
   ```

   | Error | Likely cause |
   |---|---|
   | `ConnectError` | DNS failure, nothing listening, or a firewall in between |
   | `ConnectTimeout`, `ReadTimeout` | Target overloaded, or packets dropped by a NetworkPolicy |
   | `expected 200, got 5xx` | The target is running but broken |

2. Try the same request from inside the cluster:

   ```bash
   kubectl -n pulsecheck exec deploy/pulsecheck -- \
     python -c "import urllib.request; print(urllib.request.urlopen('http://demo-site', timeout=5).status)"
   ```

3. If **every** target is down, suspect PulseCheck's own network before the targets:

   ```bash
   kubectl -n pulsecheck describe networkpolicy pulsecheck
   kubectl -n kube-system get pods -l k8s-app=kube-dns
   ```

4. If the target runs in this cluster, look at its pods and endpoints:

   ```bash
   kubectl -n pulsecheck get pods,endpointslices
   ```

## PulseCheckTargetSlow

**Meaning:** the slowest 5% of checks have taken more than 2 seconds for 10 minutes.

1. Open the *Check duration* panel in Grafana. One slow target points to that target.
   All targets slow together points to PulseCheck or its network.
2. Check whether PulseCheck itself is short of resources:

   ```bash
   kubectl -n pulsecheck describe pods -l app.kubernetes.io/name=pulsecheck
   ```

## PulseCheckMissing

**Meaning:** Prometheus cannot scrape any replica. Outages would now go unnoticed, so
treat this as more urgent than a single target being down.

1. Look at the pods and their latest events:

   ```bash
   kubectl -n pulsecheck get pods
   kubectl -n pulsecheck describe pods -l app.kubernetes.io/name=pulsecheck
   ```

2. Match the pod status:

   | Status | Look at |
   |---|---|
   | `CrashLoopBackOff` | `kubectl -n pulsecheck logs deploy/pulsecheck --previous`, often an invalid target list |
   | `ImagePullBackOff` | the image name and tag in the Helm values |
   | `Pending` | node resources, in the events of `describe` |
   | `CreateContainerConfigError` | a missing Secret or ConfigMap |
   | `Running` but not ready | `/readyz` stays at 503 until the first round of checks ends |

3. If it started with a release, go back to the previous one:

   ```bash
   helm -n pulsecheck history pulsecheck
   helm -n pulsecheck rollback pulsecheck
   ```

4. If the pods are healthy, the scrape is the problem. Check that the `ServiceMonitor`
   exists and that the Service still selects the pods:

   ```bash
   kubectl -n pulsecheck get servicemonitor,endpointslices
   ```
