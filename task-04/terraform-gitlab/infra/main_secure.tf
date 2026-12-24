terraform {
  required_providers {
    yandex = {
      source = "yandex-cloud/yandex"
    }
  }
}

provider "yandex" {
  cloud_id  = var.cloud_id
  folder_id = var.folder_id
  zone      = var.zone
}

variable "cloud_id" {
  type = string
}

variable "folder_id" {
  type = string
}

variable "zone" {
  type    = string
  default = "ru-central1-a"
}

data "yandex_compute_image" "os" {
  family = "ubuntu-2204-lts"
}

variable "disk_kms_key_id" {
  description = "ID существующего симметричного ключа KMS для загрузочного диска"
  type        = string
}

resource "yandex_compute_instance" "private-vm" {
  name        = "private-vm"
  platform_id = "standard-v3"
  zone        = var.zone

  resources {
    cores  = 2
    memory = 4
  }

  boot_disk {
    initialize_params {
      image_id   = data.yandex_compute_image.os.id
      size       = 20
      kms_key_id = var.disk_kms_key_id
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.default.id
    nat                = false
    security_group_ids = [yandex_vpc_security_group.private-vm.id]
  }
}

resource "yandex_vpc_security_group" "private-vm" {
  name       = "private-vm-sg"
  network_id = yandex_vpc_network.default.id

  ingress {
    description    = "SSH within the private subnet"
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = yandex_vpc_subnet.default.v4_cidr_blocks
  }
}

resource "yandex_vpc_network" "default" {
  name = "default-network"
}

resource "yandex_vpc_subnet" "default" {
  name           = "default-subnet"
  zone           = var.zone
  network_id     = yandex_vpc_network.default.id
  v4_cidr_blocks = ["10.0.1.0/24"]
}
