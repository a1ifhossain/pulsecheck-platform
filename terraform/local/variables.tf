variable "cluster_name" {
  description = "Name of the kind cluster"
  type        = string
  default     = "pulsecheck"
}

variable "node_image" {
  description = "Kubernetes node image, pinned by digest"
  type        = string
  default     = "kindest/node:v1.36.4@sha256:099e049362a1526b2db71494e1947aae99bd16290d7c895f2b7ea312e3cbfaed"
}

variable "host_ports" {
  description = "NodePorts to publish on localhost, as node port = host port"
  type        = map(number)
  default = {
    30080 = 8088 # PulseCheck
    30030 = 3030 # Grafana
  }
}

variable "monitoring_chart_version" {
  description = "Version of the kube-prometheus-stack chart"
  type        = string
  default     = "96.11.2"
}
