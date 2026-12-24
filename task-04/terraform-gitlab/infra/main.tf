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

resource "yandex_compute_instance" "public-vm" {
  name        = "public-vm"
  platform_id = "standard-v3"
  zone        = var.zone

  resources {
    cores  = 2
    memory = 4
  }


  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.os.id
      size     = 20
      # НЕБЕЗОПАСНО: диск не зашифрован
    }
  }


  network_interface {
    subnet_id = yandex_vpc_subnet.default.id
    nat       = true # НЕБЕЗОПАСНО: публичный IP
    # НЕБЕЗОПАСНО: нет security_group_ids
  }

  metadata = {
    user-data = <<-SCRIPT
      #!/bin/bash
      apt-get update
      apt-get install -y nginx
    SCRIPT
    # НЕБЕЗОПАСНО: пароль в открытом виде
    password = "admin123"
  }
}

# НЕБЕЗОПАСНО: открытая Security Group
resource "yandex_vpc_security_group" "open-sg" {
  name        = "open-security-group"
  description = "Open security group"
  network_id  = yandex_vpc_network.default.id

  ingress {
    protocol       = "TCP"
    description    = "SSH open"
    port           = 22
    v4_cidr_blocks = ["0.0.0.0/0"] # НЕБЕЗОПАСНО
  }

  egress {
    protocol       = "ANY"
    description    = "Outbound unrestricted"
    v4_cidr_blocks = ["0.0.0.0/0"]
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
