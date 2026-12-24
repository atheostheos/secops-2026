data "yandex_compute_instance_group" "k8s_workers" {
  instance_group_id = yandex_kubernetes_node_group.devsecops-nodes.instance_group_id
}

locals {
  cluster_ipv4_range = "10.96.0.0/16"
  service_ipv4_range = "10.112.0.0/16"
  k8s_worker_nodes = sort(distinct([
    for ip in compact(data.yandex_compute_instance_group.k8s_workers.instances[*].network_interface[0].nat_ip_address) :
    "${ip}/32"
  ]))
}

# Managed Kubernetes кластер
resource "yandex_kubernetes_cluster" "devsecops-cluster" {
  name        = var.cluster_name
  description = "Kubernetes кластер для DevSecOps"
  network_id  = yandex_vpc_network.devsecops-net.id

  master {
    public_ip = true
    version   = var.k8s_version

    zonal {
      zone      = var.zone
      subnet_id = yandex_vpc_subnet.devsecops-subnet.id
    }

    security_group_ids = [yandex_vpc_security_group.k8s-sg.id]
  }

  service_account_id      = yandex_iam_service_account.devsecops-sa.id
  node_service_account_id = yandex_iam_service_account.devsecops-sa.id

  network_policy_provider = "CALICO"
  cluster_ipv4_ranges     = [local.cluster_ipv4_range]
  service_ipv4_range      = local.service_ipv4_range

  depends_on = [
    yandex_resourcemanager_folder_iam_binding.editor,
    yandex_resourcemanager_folder_iam_binding.cr-puller,
    yandex_resourcemanager_folder_iam_binding.k8s-cluster-api
  ]

}

# Группа нод (worker nodes)
# ВНИМАНИЕ: nat = true для доступа к интернету (скачивание образов)
resource "yandex_kubernetes_node_group" "devsecops-nodes" {
  cluster_id = yandex_kubernetes_cluster.devsecops-cluster.id
  name       = "devsecops-nodes"
  version    = var.k8s_version

  instance_template {
    platform_id = "standard-v3"
    resources {
      memory = var.node_memory
      cores  = var.node_cores
    }
    boot_disk {
      type = "network-hdd"
      size = 50
    }
    network_interface {
      subnet_ids         = [yandex_vpc_subnet.devsecops-subnet.id]
      security_group_ids = [yandex_vpc_security_group.k8s-sg.id]
      nat                = true # ВАЖНО: доступ в интернет для скачивания образов
    }
  }

  scale_policy {
    fixed_scale {
      size = var.node_count
    }
  }

  allocation_policy {
    location {
      zone = var.zone
    }
  }
}
