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

  # Исходящие правила (Egress) - разрешаем все
  egress {
    description    = "Allow all egress"
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}
