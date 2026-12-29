# A two-node Kubernetes cluster in Docker, with Prometheus and Grafana installed.

resource "kind_cluster" "this" {
  name            = var.cluster_name
  node_image      = var.node_image
  kubeconfig_path = abspath("${path.root}/kubeconfig")
  wait_for_ready  = true

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    node {
      role = "control-plane"

      # Reach the NodePort services from this machine only
      dynamic "extra_port_mappings" {
        for_each = var.host_ports
        content {
          container_port = extra_port_mappings.key
          host_port      = extra_port_mappings.value
          listen_address = "127.0.0.1"
        }
      }
    }

    node {
      role = "worker"
    }
  }
}

resource "helm_release" "monitoring" {
  name             = "monitoring"
  namespace        = "monitoring"
  create_namespace = true
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = var.monitoring_chart_version
  timeout          = 1800 # the images are large and can take a while on a slow line
  values           = [file("${path.root}/../../monitoring/kube-prometheus-stack.yaml")]
}
