variable "token" {
  description = "Токен Yandex Cloud"
  type        = string
  sensitive   = true
}

variable "cloud_id" {
  description = "Идентификатор облака Yandex Cloud"
  type        = string
}

variable "folder_id" {
  description = "Идентификатор каталога в Yandex Cloud"
  type        = string
}

variable "zone" {
  description = "Зона доступности по умолчанию"
  type        = string
  default     = "ru-central1-a"
}

variable "access_ip" {
  type        = string
  description = "Your public IP address for access to instances"
}

variable "cluster_name" {
  description = "Имя Kubernetes кластера"
  type        = string
  default     = "devsecops-cluster"
}

variable "registry_name" {
  description = "Имя Container Registry"
  type        = string
  default     = "devsecops-reg"
}

variable "k8s_version" {
  description = "Версия Kubernetes"
  type        = string
  default     = "1.35" # Рекомендуется проверять актуальную версию перед деплоем. Посмотреть доступные версии Kubernetes: yc managed-kubernetes version list
}

variable "node_count" {
  description = "Количество нод в кластере"
  type        = number
  default     = 2
}

variable "node_memory" {
  description = "Объем RAM на ноде (в ГБ)"
  type        = number
  default     = 4
}

variable "node_cores" {
  description = "Количество vCPU на ноде"
  type        = number
  default     = 2
}

variable "gitlab_instance_name" {
  description = "Имя инстанса Yandex Managed GitLab"
  type        = string
  default     = "devsecops-gitlab"
}

# НОВЫЕ ПЕРЕМЕННЫЕ ДЛЯ GITLAB
variable "gitlab_admin_login" {
  description = "Логин администратора GitLab"
  type        = string
}

variable "gitlab_admin_email" {
  description = "Email администратора GitLab"
  type        = string
}

variable "gitlab_admin_password" {
  description = "Пароль администратора GitLab"
  type        = string
  sensitive   = true
}
