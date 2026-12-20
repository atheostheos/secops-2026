# Лабораторная работа №2: Автоматизация Security Testing в CI/CD

Репозиторий лабораторной работы - [secops-2026](https://github.com/atheostheos/secops-2026/tree/tasks/task-02)

## Сервисный аккаунт

Создаем сервисный аккаунт `devsecops-sa`:

```bash

>> yc iam service-account create --name devsecops-sa

id: ajedbqohnqm3l4gsjbtg
folder_id: ...
created_at: "2026-12-13T14:20:25Z"
name: devsecops-sa
status: ACTIVE

>> SA_ID=$(yc iam service-account get --name devsecops-sa --format json | jq -r '.id')

```

Назначаем роли сервисному аккаунту:

```bash
>> FOLDER_ID=$(yc resource-manager folder get --name secops --format json | jq -r '.id')

>> yc resource-manager folder add-access-binding $FOLDER_ID \
--role editor \
--subject serviceAccount:$SA_ID

>> yc resource-manager folder add-access-binding $FOLDER_ID \
--role container-registry.images.pusher \
--subject serviceAccount:$SA_ID

>> yc resource-manager folder add-access-binding $FOLDER_ID \
--role container-registry.images.puller \
--subject serviceAccount:$SA_ID

>> yc resource-manager folder add-access-binding $FOLDER_ID \
--role k8s.cluster-api.viewer \
--subject serviceAccount:$SA_ID

>> yc resource-manager folder add-access-binding $FOLDER_ID \
--role gitlab.admin \
--subject serviceAccount:$SA_ID

>> yc resource-manager folder list-access-bindings $FOLDER_ID 
+----------------------------------+----------------+----------------------+
|             ROLE ID              |  SUBJECT TYPE  |      SUBJECT ID      |
+----------------------------------+----------------+----------------------+
| editor                           | serviceAccount | ...                  |
| container-registry.images.pusher | serviceAccount | ...                  |
| k8s.cluster-api.viewer           | serviceAccount | ...                  |
| gitlab.admin                     | serviceAccount | ...                  |
| container-registry.images.puller | serviceAccount | ...                  |
+----------------------------------+----------------+----------------------+

```

Создаем авторизованный ключ для сервисного аккаунта:

```bash
>> yc iam key create --service-account-name devsecops-sa --output .secrets/devsecops-sa.json
...
created_at: "2026-12-13T14:37:48.665982902Z"
key_algorithm: RSA_2048
```

Создаем реестр Container Registry:

```bash
>> yc container registry create --name devsecops-reg
id: crp4hadt6coq25q4u7ca
folder_id: ...
name: devsecops-reg
status: ACTIVE
created_at: "2026-12-13T14:43:37.141Z"
```

## Подготовка облачной инфраструктуры

### Создание терраформ проекта

Собираем все терраформ конфиги в проект.

[Ссылка на терраформ конфиги](https://github.com/atheostheos/secops-2026/tree/tasks/task-02/task-02/terraform)

Для запуска потребовалось изменить некоторые требования и формат их описания в соответсвии с текущей версией провайдера. Например:

- Для `k8s-sg` потребовались некоторые дополнительные изменения ингресса для корректной работы хэлфчеков в сответсвтии с [официальной документацией](https://yandex.cloud/en/docs/managed-kubernetes/operations/connect/security-groups)
- Для получения запросов из кластера в гитлаб потребовалось добавить в ингресс айпи нод

### Проверка конфигов и добавление уже имеющихся сущностей

Проверяем состояние конфигураций:

```bash
>> terraform validate
Success! The configuration is valid.
```

Сервисный аккаунт и реестр контейнеров у нас уже есть, добавляем их чтобы не пересоздавать:

```bash
>> SA_ID=$(yc iam service-account get devsecops-sa --folder-name secops --format json | jq -er '.id')

>> REGISTRY_ID=$(yc container registry get devsecops-reg --folder-name secops --format json | jq -er '.id')

>> terraform import 'yandex_iam_service_account.devsecops-sa' "$SA_ID"
yandex_iam_service_account.devsecops-sa: Importing from ID "ajedbqohnqm3l4gsjbtg"...
yandex_iam_service_account.devsecops-sa: Import prepared!
  Prepared yandex_iam_service_account for import
yandex_iam_service_account.devsecops-sa: Refreshing state...

Import successful!

The resources that were imported are shown above. These resources are now in
your Terraform state and will henceforth be managed by Terraform.

>> terraform import 'yandex_container_registry.devsecops-reg' "$REGISTRY_ID"
yandex_container_registry.devsecops-reg: Importing from ID "crp4hadt6coq25q4u7ca"...
yandex_container_registry.devsecops-reg: Import prepared!
  Prepared yandex_container_registry for import
yandex_container_registry.devsecops-reg: Refreshing state...

Import successful!

The resources that were imported are shown above. These resources are now in
your Terraform state and will henceforth be managed by Terraform. 
```

## Развертывание инфраструкутры

Потребовалось поднять квоты на общий объем HDD-дисков для Compute Cloud.

```bash
>> terraform plan -out=.tfplan
yandex_container_registry.devsecops-reg: Refreshing state... [id=crp4hadt6coq25q4u7ca]
yandex_iam_service_account.devsecops-sa: Refreshing state... [id=ajedbqohnqm3l4gsjbtg]

Terraform used the selected providers to generate the following execution plan. Resource actions are indicated with the following symbols:
  + create
  ~ update in-place

Terraform will perform the following actions:  
...  
Plan: 12 to add, 1 to change, 0 to destroy.

Changes to Outputs:
  + cluster_id              = (known after apply)
  + gitlab_fqdn             = "devsecops-gitlab.gitlab.yandexcloud.net"
  
>> terraform apply .tfplan
yandex_vpc_network.devsecops-net: Creating...
yandex_resourcemanager_folder_iam_binding.cr-pusher: Creating...
yandex_resourcemanager_folder_iam_binding.k8s-cluster-api: Creating...
yandex_resourcemanager_folder_iam_binding.editor: Creating...
yandex_resourcemanager_folder_iam_binding.cr-puller: Creating...
yandex_resourcemanager_folder_iam_binding.gitlab-admin: Creating...
yandex_vpc_network.devsecops-net: Creation complete after 3s [id=enpa472218d329bvqpru]
yandex_vpc_subnet.devsecops-subnet: Creating...
yandex_vpc_security_group.k8s-sg: Creating...
yandex_vpc_security_group.gitlab-sg: Creating...
yandex_resourcemanager_folder_iam_binding.gitlab-admin: Creation complete after 3s [id=.../gitlab.admin]
yandex_vpc_subnet.devsecops-subnet: Creation complete after 1s [id=e9bd83fsonddcf9a2319]
yandex_vpc_security_group.gitlab-sg: Creation complete after 1s [id=enpeiae37o07qu9gqpr4]
yandex_gitlab_instance.devsecops-gitlab: Creating...
yandex_vpc_security_group.k8s-sg: Creation complete after 2s [id=enpp0adjmvchvm83iqbu]
yandex_resourcemanager_folder_iam_binding.k8s-cluster-api: Creation complete after 6s [id=.../k8s.cluster-api.viewer]
yandex_resourcemanager_folder_iam_binding.editor: Creation complete after 8s [id=.../editor]
yandex_resourcemanager_folder_iam_binding.cr-puller: Still creating... [00m10s elapsed]
yandex_resourcemanager_folder_iam_binding.cr-pusher: Still creating... [00m10s elapsed]
yandex_resourcemanager_folder_iam_binding.cr-puller: Creation complete after 11s [id=.../container-registry.images.puller]
yandex_kubernetes_cluster.devsecops-cluster: Creating...
yandex_resourcemanager_folder_iam_binding.cr-pusher: Creation complete after 13s [id=.../container-registry.images.pusher]
yandex_kubernetes_cluster.devsecops-cluster: Still creating... [00m10s elapsed]
...
yandex_kubernetes_cluster.devsecops-cluster: Creation complete after 7m40s [id=cathe7rlqm3772gv5h9c]
yandex_kubernetes_node_group.devsecops-nodes: Creating...
yandex_kubernetes_node_group.devsecops-nodes: Still creating... [00m10s elapsed]
...
yandex_kubernetes_node_group.devsecops-nodes: Creation complete after 11m43s [id=catrlfgae4gdgr32ovji]
yandex_gitlab_instance.devsecops-gitlab: Creating...
yandex_gitlab_instance.devsecops-gitlab: Still creating... [00m10s elapsed]
...
yandex_gitlab_instance.devsecops-gitlab: Creation complete after 18m14s [id=c17hsh11pf58b7n5t1jg]

Apply complete! Resources: 12 added, 1 changed, 0 destroyed.

Outputs:

cluster_id = "cathe7rlqm3772gv5h9c"
get_credentials_command = "yc managed-kubernetes cluster get-credentials devsecops-cluster --external"
gitlab_fqdn = "devsecops-gitlab.gitlab.yandexcloud.net"
registry_id = "crp4hadt6coq25q4u7ca"
```

После создания гитлаба вручную добавляем `gitlab-sg` security group:

![alt text](assets/image.png)

Подключаем kubectl к нашему кластеру:

```bash
>> yc managed-kubernetes cluster get-credentials devsecops-cluster --external

>> kubectl get nodes
NAME                        STATUS   ROLES    AGE   VERSION
cl168fc1ra1jiruvc3u6-arig   Ready    <none>   33m   v1.35.1
cl168fc1ra1jiruvc3u6-ewir   Ready    <none>   38m   v1.35.1 
```

## Настройка GitLab

Получаем домен созданного гитлаба

```bash
>> yc managed-gitlab instance get devsecops-gitlab --format json | jq -r '.domain'
devsecops-gitlab.gitlab.yandexcloud.net
```

На почту пришло уведомление о создании аккаунта, создаем пароль:

![alt text](assets/image-2.png)

Заходим с логином и паролем:

![alt text](assets/image-3.png)

Создаем пустой проект:

![alt text](assets/image-4.png)

## Подготовка пространств имен в Kubernetes

Создаем неймспейсы и указываем текущее соединение, перед созданием убеждаемся что у нас корректный кластер:

```bash
>> kubectl config current-context
yc-devsecops-cluster
>> kubectl create namespace gitlab-runner
namespace/gitlab-runner created
>> kubectl create namespace defectdojo
namespace/defectdojo created
>> kubectl get namespaces
NAME              STATUS   AGE
default           Active   63m
defectdojo        Active   5m3s
gitlab-runner     Active   5m7s
kube-node-lease   Active   63m
kube-public       Active   63m
kube-system       Active   63m
yandex-system     Active   62m
```

## Подготовка OWASP Juice Shop

### Получение Juice Shop

```bash
>> git submodule add https://github.com/juice-shop/juice-shop.git
Cloning into '...'...
...

>> cd juice-shop

>> git remote rename origin upstream
Renaming remote references: 100% (7/7), done.

>> git remote add origin https://devsecops-gitlab.gitlab.yandexcloud.net/devsecops/juice-shop-devsecops.git

>> git checkout -b devsecops-lab
Switched to a new branch 'devsecops-lab'

>> git push -u origin devsecops-lab
...
To https://devsecops-gitlab.gitlab.yandexcloud.net/devsecops/juice-shop-devsecops.git
 * [new branch]          devsecops-lab -> devsecops-lab
branch 'devsecops-lab' set up to track 'origin/devsecops-lab'.
```

![alt text](assets/image-5.png)

### Создание  Dockerfile

Меняем Dockerfile, чтобы не собирать образ с нуля:

```bash
FROM bkimminich/juice-shop:latest

EXPOSE 3000
CMD ["npm", "start"]
```

## Установка Defect Dojo

```bash
>> helm repo add defectdojo 'https://charts.defectdojo.com'
"defectdojo" has been added to your repositories

>> helm repo update
Hang tight while we grab the latest from your chart repositories...
...Successfully got an update from the "defectdojo" chart repository
Update Complete. ⎈Happy Helming!⎈

>> helm install defectdojo defectdojo/defectdojo \
--namespace defectdojo \
--create-namespace \
--values dojo-values.yaml
NAME: defectdojo
LAST DEPLOYED: Sat Dec 19 14:02:32 2026
NAMESPACE: defectdojo
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
NOTES:
DefectDojo has been installed.

To use it, go to <https://defectdojo.default.minikube.local>.

Log in with username admin.
To find out the password, run the following command:

    echo "DefectDojo admin password: $(kubectl \
      get secret defectdojo \
      --namespace=defectdojo \
      --output jsonpath='{.data.DD_ADMIN_PASSWORD}' \
      | base64 --decode)"
  
>> kubectl get pods -n defectdojo
NAME                                        READY   STATUS    RESTARTS   AGE
defectdojo-celery-beat-57dcf75bc6-8kp9q     1/1     Running   0          50m
defectdojo-celery-worker-59954b47d8-nh9st   1/1     Running   0          50m
defectdojo-django-65b8996f84-xjpqm          2/2     Running   0          50m
defectdojo-postgresql-0                     1/1     Running   0          50m
defectdojo-valkey-0                         1/1     Running   0          50m

>> DEFECTDOJO_IP=$(kubectl get svc -n defectdojo defectdojo-django \
-o jsonpath='{.status.loadBalancer.ingress[0].ip}')
echo "Defect Dojo доступен по адресу: http://$DEFECTDOJO_IP"

Defect Dojo доступен по адресу: http://89.169.137.162
```

Для корректного отображения после создания лоад балансера потребовалось добавить `host` и `siteUrl` и через хелм обновить состояние.

Заходим в defectdojo и берем api-token для гитлаба:

![alt text](assets/image-14.png)

Для корректной отправки репортов c СI создаем новый Asset для Juice Shop:

![alt text](assets/image-15.png)

Создаем новый engagement:

![alt text](assets/image-16.png)

## Настройка CI/CD

### Создание Runner'a

В `Managed Service for GitLab` в документации есть упоминение создания ранеров [через этот же сервис](https://yandex.cloud/en/docs/managed-gitlab/operations/runner), но на данный момент такая опция по какой-то причине отсуствует.

Поэтому раннер был создан внутри кластера:

- Регистрируем раннера в GitLab, при создании получаем его токен
- Настраиваем и создаем раннера через helm:

```
>> helm repo add gitlab https://charts.gitlab.io
"gitlab" has been added to your repositories

>> helm repo update gitlab
Hang tight while we grab the latest from your chart repositories...
...Successfully got an update from the "gitlab" chart repository
Update Complete. ⎈Happy Helming!⎈

>> helm upgrade --install gitlab-runner gitlab/gitlab-runner \
  --kube-context yc-devsecops-cluster \
  --namespace gitlab-runner \
  --create-namespace \
  --values gitlab-runner-values.yaml \
  --set-string 'runnerToken=...' \
  --set-string 'gitlabUrl=https://devsecops-gitlab.gitlab.yandexcloud.net/'
  --wait --timeout 5m
Release "gitlab-runner" does not exist. Installing it now.
NAME: gitlab-runner
LAST DEPLOYED: Sat Dec 19 20:16:36 2026
NAMESPACE: gitlab-runner
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
TEST SUITE: None
NOTES:
Your GitLab Runner should now be registered against the GitLab instance reachable at: "https://devsecops-gitlab.gitlab.yandexcloud.net/"

Runner namespace "gitlab-runner" was found in runners.config template.

#############################################################################################
## WARNING: You enabled `rbac` without specifying if a service account should be created.  ##
## Please set `serviceAccount.create` to either `true` or `false`.                         ##
## For backwards compatibility a service account will be created.                          ##
#############################################################################################
```

Раннер активен:

![alt text](assets/image-13.png)

### Добавление переменных для пайплайна

Добавляем переменные для работы CI/CD:

![alt text](assets/image-20.png)

Для корректной работы kubectl внутри пайплайна потребовалось создать [сервисный аккаунт](https://github.com/atheostheos/secops-2026/blob/tasks/task-02/task-02/k8s/gitlab-deployer-rbac.yaml) внутри кластера и выполнять операции от его лица.

Добавляем новый `Dockerfile` и `.gitlab-ci.yml` в репозиторий

```bash
>> git status
On branch devsecops-lab
Your branch is up to date with 'origin/devsecops-lab'.

Changes to be committed:
  (use "git restore --staged <file>..." to unstage)
	new file:   .gitlab-ci.yml
	modified:   Dockerfile

>> git commit -am "added ci/cd and updated Dockerfile"

>> git push origin
To https://devsecops-gitlab.gitlab.yandexcloud.net/devsecops/juice-shop-devsecops.git
   2ce4a9b3f..4d3404218  devsecops-lab -> devsecops-lab
```

После нескольких дополнительных исправлений, получаем рабочий пайплайн:

![alt text](assets/image-21.png)

Открываем ссылку на Juice Shop из джобы деплоя:

![alt text](assets/image-18.png)

В Defect Dojo появились репорты с уязвимостями, для удобства анализа была добавлена отправка репортов со всех джоб со сканами:

![alt text](assets/image-22.png)

## Анализ результатов и экспулатация Juice Shop

### Изучение отчетов

[Ссылка на сохраненные репорты](https://github.com/atheostheos/secops-2026/tree/tasks/task-02/task-02/reports)


| № | Инструмент | Уязвимость                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       | CVE             | Серьезность | Рекомендация                                                                                         |
| -- | -------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------- | ---------------------- | ---------------------------------------------------------------------------------------------------------------- |
| 1  | Semgrep              | **javascript.sequelize.security.audit.sequelize-injection-express.express-sequelize-injection**<br><br>Detected a sequelize statement that is tainted by user-input. This could lead to SQL injection if the variable is user-controlled and is not properly sanitized.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |                 | High                   | In order to prevent SQL injection, it is recommended to use parameterized queries or prepared statements.        |
| 2  | Trivy Filesystem     | **Jsonwebtoken 0.4.0**<br><br>In jsonwebtoken node module before 4.2.2 it is possible for an attacker to bypass verification when a token digitally signed with an asymmetric key (RS/ES family) of algorithms but instead the attacker send a token digitally signed with a symmetric algorithm (HS* family).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             | CVE-2015-9235   | Critical               | Fixed version: 4.2.2                                                                                             |
| 3  | Trivy Container      | **Handlebars 4.7.9**<br><br>Handlebars provides the power necessary to let users build semantic templates. From 4.0.0 until 4.7.10, Handlebars.compile() and Handlebars.precompile() accept pre-parsed AST objects while validating only selected PathExpression, NumberLiteral, and BooleanLiteral values. This issue bypasses the AST validation introduced in version 4.7.9 for CVE-2026-33937. An attacker who can supply an object instead of a template string can place JavaScript expressions in unchecked values such as Program.blockParams.length, a non-PathExpression parameter depth, a non-string StringLiteral.value, or a non-string PathExpression.original. The compiler emits those values into generated JavaScript, causing code execution in the server process when compile output renders or wherever precompile output is loaded. Applications that pass only template strings are not affected. | CVE-2026-106446 | Critical               | Fixed version: 4.7.10                                                                                            |
| 4  | Gitleaks             | Hard Coded Detected a Generic API Key, Potentially Exposing Access to Various Services and Sensitive Operations. Found in data/static/users.yml                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |                 | High                   |                                                                                                                  |
| 5  | Trivy Container      | **Crypto-Js 3.3.0**<br><br>crypto-js is a JavaScript library of crypto standards. Prior to version 4.2.0, crypto-js PBKDF2 is 1,000 times weaker than originally specified in 1993, and at least 1,300,000 times weaker than current industry standard. This is because it both defaults to SHA1, a cryptographic hash algorithm considered insecure since at least 2005, and defaults to one single iteration, a 'strength' or 'difficulty' value specified at 1,000 when specified in 1993. PBKDF2 relies on iteration count as a countermeasure to preimage and collision attacks. If used to protect passwords, the impact is high. If used to generate signatures, the impact is high.                                                                                                                                                                                                                                | CVE-2023-46233  | Critical               | Fixed version: 4.2.0<br><br>As a workaround, configure crypto-js to use SHA256 with at least 250,000 iterations. |

## Экспулатация Juice Shop

### SQL Injection

![alt text](assets/image-23.png)

![alt text](assets/image-24.png)

### XSS

Не получилось воспроизвести.

### IDOR

Переотправляем запрос на корзину с другим айди:

![alt text](assets/image-29.png)

### Broken Authentication

Не удалось найти.

### Sensitive data exposure

В About Us есть ссылка на Terms of Use (`ftp/legal.md`).
Открываем `/ftp` и гуляем по файлам:

![alt text](assets/image-30.png)

![alt text](assets/image-31.png)

## Удаление ресурсов

Перед удалением ресурсов требуется очистить реестр образов, иначе удаление реестра не выполнится.

```bash
>> terraform plan --destroy
...
Plan: 0 to add, 0 to change, 14 to destroy
...

>> terraform destroy
...
Plan: 0 to add, 0 to change, 14 to destroy
...
Do you really want to destroy all resources?
  Terraform will destroy all your managed infrastructure, as shown above.
  There is no undo. Only 'yes' will be accepted to confirm.

  Enter a value: yes

yandex_resourcemanager_folder_iam_binding.gitlab-admin: Destroying... [id=.../gitlab.admin]
yandex_resourcemanager_folder_iam_binding.cr-pusher: Destroying... [id=.../container-registry.images.pusher]
yandex_gitlab_instance.devsecops-gitlab: Destroying... [id=c17hsh11pf58b7n5t1jg]
yandex_container_registry.devsecops-reg: Destroying... [id=crp4hadt6coq25q4u7ca]
yandex_resourcemanager_folder_iam_binding.cr-pusher: Destruction complete after 4s
yandex_resourcemanager_folder_iam_binding.gitlab-admin: Destruction complete after 6s
yandex_gitlab_instance.devsecops-gitlab: Still destroying... [id=c17hsh11pf58b7n5t1jg, 00m10s elapsed]
...
yandex_gitlab_instance.devsecops-gitlab: Destruction complete after 4m41s
yandex_vpc_security_group.gitlab-sg: Destroying... [id=enpeiae37o07qu9gqpr4]
yandex_vpc_security_group.gitlab-sg: Destruction complete after 3s
yandex_kubernetes_node_group.devsecops-nodes: Destroying... [id=catrlfgae4gdgr32ovji]
yandex_kubernetes_node_group.devsecops-nodes: Still destroying... [id=catrlfgae4gdgr32ovji, 00m10s elapsed]
...
yandex_kubernetes_node_group.devsecops-nodes: Destruction complete after 1m34s
yandex_kubernetes_cluster.devsecops-cluster: Destroying... [id=cathe7rlqm3772gv5h9c]
yandex_kubernetes_cluster.devsecops-cluster: Still destroying... [id=cathe7rlqm3772gv5h9c, 00m10s elapsed]
...
yandex_kubernetes_cluster.devsecops-cluster: Destruction complete after 1m33s
yandex_resourcemanager_folder_iam_binding.k8s-cluster-api: Destroying... [id=.../k8s.cluster-api.viewer]
yandex_resourcemanager_folder_iam_binding.cr-puller: Destroying... [id=.../container-registry.images.puller]
yandex_resourcemanager_folder_iam_binding.editor: Destroying... [id=.../editor]
yandex_vpc_subnet.devsecops-subnet: Destroying... [id=e9bd83fsonddcf9a2319]
yandex_vpc_security_group.k8s-sg: Destroying... [id=enpp0adjmvchvm83iqbu]
yandex_vpc_security_group.k8s-sg: Destruction complete after 0s
yandex_vpc_subnet.devsecops-subnet: Destruction complete after 1s
yandex_vpc_network.devsecops-net: Destroying... [id=enpa472218d329bvqpru]
yandex_vpc_network.devsecops-net: Destruction complete after 1s
yandex_resourcemanager_folder_iam_binding.cr-puller: Destruction complete after 2s
yandex_resourcemanager_folder_iam_binding.editor: Destruction complete after 5s
yandex_resourcemanager_folder_iam_binding.k8s-cluster-api: Destruction complete after 7s
yandex_iam_service_account.devsecops-sa: Destroying... [id=ajedbqohnqm3l4gsjbtg]
yandex_iam_service_account.devsecops-sa: Still destroying... [id=ajedbqohnqm3l4gsjbtg, 00m10s elapsed]
...
yandex_iam_service_account.devsecops-sa: Destruction complete after 31s
yandex_container_registry.devsecops-reg: Destroying... [id=crp4hadt6coq25q4u7ca]
yandex_container_registry.devsecops-reg: Still destroying... [id=crp4hadt6coq25q4u7ca, 00m10s elapsed]
yandex_container_registry.devsecops-reg: Destruction complete after 46s

Destroy complete! Resources: 14 destroyed.

```

Так же потребовалось вручную удалить hdd диски k8s нод.
