# Сервисный аккаунт для управления ресурсами
resource "yandex_iam_service_account" "devsecops-sa" {
  name        = "devsecops-sa"
  description = "Сервисный аккаунт для DevSecOps стенда"
}

# Назначение роли editor на весь каталог
resource "yandex_resourcemanager_folder_iam_binding" "editor" {
  folder_id = var.folder_id
  role      = "editor"
  members = [
    "serviceAccount:${yandex_iam_service_account.devsecops-sa.id}"
  ]
}

# Назначение роли для доступа к Container Registry (push/pull)
resource "yandex_resourcemanager_folder_iam_binding" "cr-pusher" {
  folder_id = var.folder_id
  role      = "container-registry.images.pusher"
  members = [
    "serviceAccount:${yandex_iam_service_account.devsecops-sa.id}"
  ]
}

resource "yandex_resourcemanager_folder_iam_binding" "cr-puller" {
  folder_id = var.folder_id
  role      = "container-registry.images.puller"
  members = [
    "serviceAccount:${yandex_iam_service_account.devsecops-sa.id}"
  ]
}

# Назначение роли для доступа к Kubernetes API
resource "yandex_resourcemanager_folder_iam_binding" "k8s-cluster-api" {
  folder_id = var.folder_id
  role      = "k8s.cluster-api.viewer"
  members = [
    "serviceAccount:${yandex_iam_service_account.devsecops-sa.id}"
  ]
}

# Назначение роли для управления GitLab
resource "yandex_resourcemanager_folder_iam_binding" "gitlab-admin" {
  folder_id = var.folder_id
  role      = "gitlab.admin"
  members = [
    "serviceAccount:${yandex_iam_service_account.devsecops-sa.id}"
  ]
}

resource "yandex_resourcemanager_folder_iam_binding" "lockbox-payload-viewer" {
  folder_id = var.folder_id
  role      = "lockbox.payloadViewer"
  members = [
    "serviceAccount:${yandex_iam_service_account.devsecops-sa.id}"
  ]
}

resource "yandex_resourcemanager_folder_iam_member" "kms-encrypter-decrypter" {
  folder_id = var.folder_id
  role      = "kms.keys.encrypterDecrypter"
  member    = "serviceAccount:${yandex_iam_service_account.devsecops-sa.id}"
}
