# Выводы
output "cluster_id" {
  value = yandex_kubernetes_cluster.monitoring-cluster.id
}

output "get_credentials_command" {
  value = "yc managed-kubernetes cluster get-credentials ${var.cluster_name} --external"
}
