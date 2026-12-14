resource "yandex_vpc_security_group" "gitlab-sg" {
  name        = "gitlab-sg"
  description = "Безопасность для Yandex Managed GitLab"
  network_id  = yandex_vpc_network.devsecops-net.id

  ingress {
    description    = "GitLab HTTPS access"
    port           = 443
    protocol       = "TCP"
    v4_cidr_blocks = [var.access_ip]
  }
  # Доступ к GitLab SSH (для git push/pull)
  ingress {
    description    = "GitLab SSH access"
    port           = 22
    protocol       = "TCP"
    v4_cidr_blocks = [var.access_ip]
  }
  ingress {
    description    = "GitLab Let's Encrypt HTTP validation"
    port           = 80
    protocol       = "TCP"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description       = "GitLab load balancer health checks"
    port              = 80
    protocol          = "TCP"
    predefined_target = "loadbalancer_healthchecks"
  }
  ingress {
    description    = "GitLab backups"
    port           = 443
    protocol       = "TCP"
    v4_cidr_blocks = ["213.180.193.243/32"]
  }
  ingress {
    description    = "GitLab HTTPS access from Kubernetes workers"
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = local.k8s_worker_nodes
  }
  ingress {
    description    = "GitLab SSH access on alternate port"
    port           = 2222
    protocol       = "TCP"
    v4_cidr_blocks = [var.access_ip]
  }
  ingress {
    description    = "GitLab Registry access"
    port           = 5050
    protocol       = "TCP"
    v4_cidr_blocks = [var.access_ip]
  }
  # Исходящие правила для GitLab
  egress {
    description    = "Allow all egress for GitLab"
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

# Группа безопасности для Kubernetes кластера
# Принцип минимально необходимых прав (Least Privilege)
resource "yandex_vpc_security_group" "k8s-sg" {
  name        = "k8s-security-group"
  description = "Безопасность для Kubernetes кластера"
  network_id  = yandex_vpc_network.devsecops-net.id

  # Входящие правила (Ingress)
  # Доступ к Kubernetes API (порт 6443) - только с вашего IP
  ingress {
    description    = "Kubernetes API access"
    port           = 6443
    protocol       = "TCP"
    v4_cidr_blocks = [var.access_ip]
  }

  # Трафик между мастером и рабочими узлами.
  ingress {
    description       = "Internal cluster communication"
    protocol          = "ANY"
    predefined_target = "self_security_group"
  }

  ingress {
    description       = "Kubernetes load balancer health checks"
    protocol          = "TCP"
    from_port         = 0
    to_port           = 65535
    predefined_target = "loadbalancer_healthchecks"
  }

  ingress {
    description    = "Kubernetes node health checks"
    protocol       = "ICMP"
    v4_cidr_blocks = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
  }

  ingress {
    description = "Kubernetes pod and service traffic"
    protocol    = "ANY"
    v4_cidr_blocks = [
      local.cluster_ipv4_range,
      local.service_ipv4_range,
    ]
  }

  ingress {
    description    = "Kubernetes API over HTTPS"
    port           = 443
    protocol       = "TCP"
    v4_cidr_blocks = [var.access_ip]
  }

  ingress {
    description    = "Juice Shop LoadBalancer backend"
    port           = 30080
    protocol       = "TCP"
    v4_cidr_blocks = [var.access_ip]
  }

  ingress {
    description    = "DefectDojo LoadBalancer backend"
    port           = 32153
    protocol       = "TCP"
    v4_cidr_blocks = [var.access_ip]
  }

  # Исходящие правила (Egress) - разрешаем все
  egress {
    description    = "Allow all egress"
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}
