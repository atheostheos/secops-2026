resource "yandex_vpc_network" "devsecops-net" {
  name        = "devsecops-net"
  description = "Сеть для DevSecOps стенда"
}

# Создание подсети в зоне ru-central1-a
resource "yandex_vpc_subnet" "devsecops-subnet" {
  name           = "devsecops-subnet"
  description    = "Подсеть для Kubernetes и других сервисов"
  zone           = var.zone
  network_id     = yandex_vpc_network.devsecops-net.id
  v4_cidr_blocks = ["10.0.1.0/24"]
}
