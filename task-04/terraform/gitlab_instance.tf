# Yandex Managed Service for GitLab
# Документация: https://cloud.yandex.com/docs/managed-gitlab/
# Terraform провайдер: https://registry.terraform.io/providers/yandex-cloud/yandex/latest/docs/resources/gitlab_instance
resource "yandex_gitlab_instance" "devsecops-gitlab" {
  name        = var.gitlab_instance_name
  description = "GitLab для DevSecOps лабораторной работы"

  subnet_id         = yandex_vpc_subnet.devsecops-subnet.id
  approval_rules_id = "NONE" # или BASIC, STANDARD, ADVANCED

  resource_preset_id = "s2.micro" # Минимальный класс для экономии
  disk_size          = 100

  # Обязательные поля для создания инстанса
  admin_login               = var.gitlab_admin_login
  admin_email               = var.gitlab_admin_email
  domain                    = "${var.gitlab_instance_name}.gitlab.yandexcloud.net"
  backup_retain_period_days = 7

  depends_on = [yandex_vpc_security_group.gitlab-sg]
}
