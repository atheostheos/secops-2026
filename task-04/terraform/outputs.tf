# Выводы
output "registry_id" {
  value = yandex_container_registry.devsecops-reg.id
}

output "cluster_id" {
  value = yandex_kubernetes_cluster.devsecops-cluster.id
}

output "gitlab_fqdn" {
  value = yandex_gitlab_instance.devsecops-gitlab.domain
}

output "get_credentials_command" {
  value = "yc managed-kubernetes cluster get-credentials ${var.cluster_name} --external"
}

output "bucket_name" {
  value = yandex_storage_bucket.devsecops-tfstate.bucket
}
