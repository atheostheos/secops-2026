# Сервисный аккаунт для управления ресурсами
resource "yandex_iam_service_account" "monitoring-sa" {
  name        = "monitoring-sa"
  description = "Сервисный аккаунт для DevSecOps стенда"
}

# Назначение роли editor на весь каталог
resource "yandex_resourcemanager_folder_iam_binding" "editor" {
  folder_id = var.folder_id
  role      = "editor"
  members = [
    "serviceAccount:${yandex_iam_service_account.monitoring-sa.id}"
  ]
}

# Назначение роли для доступа к Kubernetes API
resource "yandex_resourcemanager_folder_iam_binding" "k8s-cluster-api" {
  folder_id = var.folder_id
  role      = "k8s.cluster-api.viewer"
  members = [
    "serviceAccount:${yandex_iam_service_account.monitoring-sa.id}"
  ]
}

