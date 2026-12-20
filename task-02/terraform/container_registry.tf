# Yandex Container Registry
resource "yandex_container_registry" "devsecops-reg" {
  name      = var.registry_name
  folder_id = var.folder_id
}
