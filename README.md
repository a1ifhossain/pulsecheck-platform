# PulseCheck Platform

[![CI](https://github.com/a1ifhossain/pulsecheck-platform/actions/workflows/ci.yml/badge.svg)](https://github.com/a1ifhossain/pulsecheck-platform/actions/workflows/ci.yml)

PulseCheck watches websites and APIs and raises an alert when one goes down. The service
is small on purpose. This repository is about everything around it: how it is built,
tested, released, monitored and recovered on Kubernetes.

The whole platform runs on a laptop with one command. It needs no cloud account and no
paid service.

![Grafana dashboard during an outage of the demo site](docs/images/grafana.png)

## What is inside

| Area | Tools | What it does |
|---|---|---|
| Service | Python, FastAPI | Checks targets on a schedule, serves a status API and Prometheus metrics |
| Container | Docker | Two-stage build, runs as a non-root user on a read-only file system |
| Infrastructure | Terraform | Creates a two-node cluster with monitoring, plus an Azure version of the platform |
| Deployment | Kubernetes, Helm | Two replicas, health probes, rolling updates, automatic rollback |
| Pipeline | GitHub Actions | Tests, scans, deploys to a throwaway cluster, then publishes the image |
| Monitoring | Prometheus, Grafana | Dashboard, three alerts with unit tests, and a [runbook](docs/runbook.md) |
| Operations | Bash | Smoke test and two failure drills |

## How it fits together

```mermaid
flowchart LR
    dev([Push to GitHub]) --> ci

    subgraph ci [GitHub Actions]
        direction TB
        checks[Test, lint,<br>validate Terraform] ~~~ image[Build and scan<br>the image]
        image --> trial[Deploy to a<br>temporary cluster]
        checks --> publish[Publish]
        trial --> publish
    end

    publish --> ghcr[(GitHub Container<br>Registry)]

    subgraph cluster [Kubernetes cluster, created by Terraform]
        direction TB
        svc[Service] --> pods[PulseCheck<br>2 replicas]
        config[ConfigMap: targets<br>Secret: admin token] --> pods
        prom[Prometheus<br>rules and alerts] -->|scrapes /metrics| pods
        grafana[Grafana] --> prom
    end

    user([User]) --> svc
    pods -->|HTTP checks| sites([Websites and APIs])
```

## Run it

You need Docker, [kind](https://kind.sigs.k8s.io), kubectl, [Helm](https://helm.sh) 4,
[Terraform](https://developer.hashicorp.com/terraform/install) and about 4 GB of free
memory. On Windows, use Git Bash or WSL.

```bash
git clone https://github.com/a1ifhossain/pulsecheck-platform.git
cd pulsecheck-platform
scripts/up.sh
```

The first run downloads about 1 GB of images. When it is done:

| | |
|---|---|
| Status API | http://localhost:8088/api/v1/status |
| API docs | http://localhost:8088/docs |
| Grafana | http://localhost:3030/d/pulsecheck |

`scripts/down.sh` deletes everything again.

To try only the service, with Prometheus and Grafana but without Kubernetes:

```bash
docker compose up --build
```

To watch your own sites, edit the `targets` list in
[`values-local.yaml`](charts/pulsecheck/values-local.yaml) and run `scripts/deploy.sh`.

## Break it on purpose

### A bad release

`scripts/rollback-drill.sh` releases an image that does not exist while it keeps calling
the API. Kubernetes keeps the old pods until new ones are ready, and Helm goes back to
the last good release by itself.

```text
Releasing an image tag that does not exist...
REVISION  STATUS      DESCRIPTION
4         superseded  Upgrade complete
5         failed      Upgrade "pulsecheck" failed: Deployment not ready
6         deployed    Rollback to 4
Requests during the bad release: 81, successful: 81
PASS  Helm rolled back and no request failed
```

### An outage

`scripts/alert-drill.sh` stops a demo website, waits for the alert, starts the site again
and waits for the all-clear.

```text
Stopping demo-site...
PASS  alert is firing after 155s
Starting demo-site again...
PASS  alert is quiet after 59s
```

Most of the first wait is deliberate. The site gets 30 seconds to shut down, and the rule
then waits a full minute, so a single failed check wakes nobody up.

## The pipeline

Every push and pull request runs [the workflow](.github/workflows/ci.yml):

1. **Test** the Python code, with at least 90% coverage.
2. **Check** shell scripts, the Dockerfile, the Helm chart, the Kubernetes schema and the
   alert rules.
3. **Validate** both Terraform stacks. The Azure stack also runs against a mocked Azure.
4. **Build and scan** the image. A serious vulnerability with a known fix stops the
   pipeline.
5. **Deploy** that image to a temporary cluster and run the smoke test from the outside.
6. **Publish** to GitHub Container Registry, only from `main` and version tags.

The image is built once. The file that was scanned and tested is the file that gets
published. Actions from other authors are pinned to a commit, so a moved tag cannot
change what runs.

## Decisions worth explaining

**A target that is down never restarts PulseCheck.** The liveness probe only checks that
the check loop is still moving. If it looked at the targets, an outage somewhere else
would restart the monitor at the moment it is needed most.

**Alerts need every replica to agree.** Each replica checks on its own, and the alert uses
the best result. A network problem on one node does not raise a false alarm.

**The monitor is monitored.** If PulseCheck itself disappears, there are no failing checks
to see. A separate alert fires when Prometheus cannot reach any replica.

**No autoscaler.** More replicas would repeat the same checks, not share them. Two are
there for availability.

**Secrets stay out of Git and Helm values.** The local script creates a random token
directly in the cluster, and the chart only refers to it by name. In the Azure version,
the cluster can read from Key Vault with its own identity.

## Security

- The container runs as a non-root user, with a read-only file system and no Linux
  capabilities.
- Pods get no Kubernetes API token, because the service never uses the API.
- A NetworkPolicy allows traffic in on the service port only, and out to DNS and web ports
  only.
- Pipeline jobs have read-only access. Only the publish job may write packages.

## Azure

[`terraform/azure`](terraform/azure) describes the same platform on Azure: a virtual
network, AKS, a container registry, Key Vault and a budget alert. Access uses managed
identities and Azure RBAC, with no shared admin accounts.

**This part has not been deployed to a real subscription.** It is validated and tested
against a mocked Azure provider, which checks the logic and the input rules but not
Azure's own limits and quotas:

```bash
cd terraform/azure
terraform init -backend=false
terraform test
```

## Folders

```text
app/                 the service, its tests and Dockerfile
charts/pulsecheck/   Helm chart, alert rules and dashboard
monitoring/          Prometheus and Grafana settings, alert tests
terraform/local/     local cluster and monitoring
terraform/azure/     network, cluster and secrets modules, with tests
scripts/             up, deploy, smoke test, drills, down
docs/runbook.md      what to do when an alert fires
```

## Limits and next steps

- Results live in memory and in Prometheus. There is no long-term history.
- Alerts show in Prometheus and Grafana. Sending them by email or chat needs Alertmanager,
  which is turned off locally to save memory.
- All checks come from one place, so a local network problem looks like an outage. Real
  uptime services check from several regions.
