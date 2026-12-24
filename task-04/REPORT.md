# Лабораторная работа №4: Безопасность облачной инфраструктуры (IaC Security)

Репозиторий лабораторной работы - [secops-2026](https://github.com/atheostheos/secops-2026/tree/tasks/task-04/task-04)

## Развертывание инфраструктуры

Копируем описание инфраструкутры с прошлых работ. Добавляем новые сущности и параметры:

- Добавляем s3 бакет для хранения состояние терраформа
- Для сервисного аккаунта даем доступы к:
  - Чтению секретов Lockbox
  - Шифрованию и расшифровке данных с помощью KMS для секретов Lockbox
- Добавляем бэкенд s3 для терраформа, применим после создания s3 хранилища

[Ссылка на конфиги](https://github.com/atheostheos/secops-2026/tree/tasks/task-04/task-04/terraform)

Разворачиваем инфраструкутру:

```bash
>> terraform init
...
Terraform has been successfully initialized!
...

>> terraform plan -out .tfplan
...
Plan: 17 to add, 0 to change, 0 to destroy.
...

>> terraform apply .tfplan
Apply complete! Resources: 17 added, 0 changed, 0 destroyed.
```

Получаем доступ к кластеру:

```bash
>> yc managed-kubernetes cluster get-credentials devsecops-cluster --external
Context 'yc-devsecops-cluster' was added as default to kubeconfig '/.../.kube/config'.
Check connection to cluster using 'kubectl cluster-info --kubeconfig /.../.kube/config'.

Note, that authentication depends on 'yc' and its config profile 'secops'.
To access clusters using the Kubernetes API, please use Kubernetes Service Account.

>> kubectl get nodes
NAME                        STATUS   ROLES    AGE   VERSION
cl1plpt72341c3ji06ph-igem   Ready    <none>   25m   v1.35.1
cl1plpt72341c3ji06ph-olac   Ready    <none>   24m   v1.35.1
```

Создаем неймспейсы:

```bash
>> kubectl create namespace gitlab-runner
namespace/gitlab-runner created

>> kubectl create namespace app
namespace/app created

>> kubectl create namespace external-secrets
namespace/external-secrets created
```

Берем креды сервисного аккаунта для миграции тераформа в S3, расскомментим backend "s3":

```bash
>> yc iam access-key create --service-account-name devsecops-sa --format json > .secrets/devsecops-sa-s3.json

>> KEY_FILE=".secrets/devsecops-sa-s3.json"
>> export AWS_ACCESS_KEY_ID="$(jq -er '.access_key.key_id' "$KEY_FILE")"
>> export AWS_SECRET_ACCESS_KEY="$(jq -er '.secret' "$KEY_FILE")"

>> terraform init -migrate-state 
- Reusing previous version of yandex-cloud/yandex from the dependency lock file
- Using previously-installed yandex-cloud/yandex v0.270.0

Initializing the backend...
bucket
  The name of the S3 bucket

  Enter a value: devsecops-tfstate-lain

Do you want to copy existing state to the new backend?
  Pre-existing state was found while migrating the previous "local" backend to the
  newly configured "s3" backend. No existing state was found in the newly
  configured "s3" backend. Do you want to copy this state to the new "s3"
  backend? Enter "yes" to copy and "no" to start with an empty state.

  Enter a value: yes


Successfully configured the backend "s3"! Terraform will automatically
use this backend unless the backend configuration changes.

Initializing provider plugins found in the state...
- Reusing previous version of yandex-cloud/yandex
- Using previously-installed yandex-cloud/yandex v0.270.0


Terraform has been successfully initialized!
```

В бакете видим сохраненное состояние:

![](assets/20261223_163654_image.png)

## Cканирование IaC в СI/CD

[Код репозитория гитлаба](https://github.com/atheostheos/secops-2026/tree/tasks/task-04/task-04/terraform-gitlab)

Присоединяем GitLab к gitlab-sg:

![](assets/20261223_161031_image.png)

Как и в прошлых заданиях создаем пароль аккаунта гитлаба. Создаем проект `iac-security-lab`:

![](assets/20261223_172846_image.png)

Получаем токен воркера в гитлабе, создаем воркера ч-з helm:

```bash
>> helm repo update
Hang tight while we grab the latest from your chart repositories...
...Successfully got an update from the "kyverno" chart repository
...Successfully got an update from the "defectdojo" chart repository
...Successfully got an update from the "gitlab" chart repository
Update Complete. ⎈Happy Helming!⎈

>> helm upgrade --install gitlab-runner gitlab/gitlab-runner \
  --namespace gitlab-runner \
  --values gitlab-runner-values.yaml \
  --set-string "runnerToken=..." \
  --set-string "gitlabUrl=https://devsecops-gitlab-lain.gitlab.yandexcloud.net" \
  --wait --timeout 5m
Release "gitlab-runner" does not exist. Installing it now.
NAME: gitlab-runner
LAST DEPLOYED: Wed Dec 23 17:41:08 2026
NAMESPACE: gitlab-runner
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
TEST SUITE: None
NOTES:
Your GitLab Runner should now be registered against the GitLab instance reachable at: "https://devsecops-gitlab-lain.gitlab.yandexcloud.net"

Runner namespace "gitlab-runner" was found in runners.config template.
```

Раннер активен:

![](assets/20261223_174321_image.png)

В репозиторий добавляем `infra/main.tf` и `.gitlab-ci.yml`:

```bash
>> git submodule add https://devsecops-gitlab-lain.gitlab.yandexcloud.net/devsecops/iac-security-lab.git
Cloning into '/Users/theros/git/secops-2026/task-04/iac-security-lab'...

>> git add .

>> git commit -am "added infra and ci"

>> git push origin
```

После доп поправок видим, что `checkov-scan` и `secret-detection` зафейлились:

![](assets/20261223_181122_image.png)

### Анализ результатов сканирования

Скачиваем артефакты, смотрим какие ошибки были найдены:


| № | Check ID                | Описание                                                                                                         | Файл                | Рекомендация                                                       | Результат |
| -- | ----------------------- | ------------------------------------------------------------------------------------------------------------------------ | ----------------------- | ------------------------------------------------------------------------------ | ------------------ |
| 1  | `CKV_YC_4`              | Ensure compute instance does not have serial console enabled                                                             | `/infra/main.tf:32–67` |                                                                                | `PASSED`           |
| 2  | `CKV_YC_19`             | Ensure security group does not contain allow-all rules                                                                   | `/infra/main.tf:70–87` |                                                                                | `PASSED`           |
| 3  | `CKV_YC_2`              | Ensure compute instance does not have public IP                                                                          | `/infra/main.tf:32–67` | Не использовать публичный айпи для машины. | `FAILED`           |
| 4  | `CKV_YC_11`             | Ensure security group is assigned to network interface                                                                   | `/infra/main.tf:32–67` | Применить к машине security group                              | `FAILED`           |
| 5  | `hashicorp-tf-password` | Identified a HashiCorp Terraform password field, risking unauthorized infrastructure configuration and security breaches | `infra/main.tf:65`      | Не указывать пароль в конфигурации явно      | `FAILED`           |

[Ссылка на репорты](https://github.com/atheostheos/secops-2026/tree/tasks/task-04/task-04/reports)

У trivy найденных уязвимостей нет.

В СI для Chekov я добавил `--skip-download`, иначе он ни в какую не хотел скачивать нужные ему артефакты из-за проблем с интернетом. Поэтому, возможно, есть не все проверки.

## Безопасное управление серкретами с Yandex Lockbox ESO

### Создание секретов в Yandex Lockbox

Создаем секрет в Lockbox, присваиваем ему пейлоад и даем доступ к секрету нашему сервисному аккаунту:

```bash
>> yc lockbox secret create \
    --name devsecops-secrets \
    --description "Secrets for DevSecOps lab"
id: ...
folder_id: ...
created_at: "2026-12-24T07:46:01.743Z"
name: devsecops-secrets
description: Secrets for DevSecOps lab
status: ACTIVE

>> yc lockbox secret add-version \
     --name devsecops-secrets \
     --payload '[{"key": "db_password", "text_value": "SecurePassword123!"}, {"key": "api_key", "text_value": "api-key-12345-abcde"}]'
id: ...
secret_id: ...
created_at: "2026-12-24T08:01:04.435Z"
status: ACTIVE
payload_entry_keys:
  - db_password
  - api_key

>> SA_ID=$(yc iam service-account get --name devsecops-sa --format json | jq -r '.id')
>> SECRET_ID=$(yc lockbox secret get --name devsecops-secrets --format json | jq -r '.id')

>> yc lockbox secret add-access-binding \
     --id $SECRET_ID \
     --role lockbox.payloadViewer \
     --subject serviceAccount:$SA_ID
done (4s)
```

В клауде видим созданный секрет, у сервисного аккаунта есть доступ на его чтение

![](assets/20261224_110334_image.png)

![](assets/20261224_110413_image.png)

![](assets/20261224_110353_image.png)

### Установка External Secrets Operator

Через helm создаем ESO:

```bash
>> helm repo add external-secrets https://charts.external-secrets.io
"external-secrets" has been added to your repositories

>> Hang tight while we grab the latest from your chart repositories...
...
...Successfully got an update from the "external-secrets" chart repository
...
Update Complete. ⎈Happy Helming!⎈

>> helm install external-secrets external-secrets/external-secrets \
--namespace external-secrets \
--create-namespace \
--set installCRDs=true
NAME: external-secrets
LAST DEPLOYED: Thu Dec 24 11:06:28 2026
NAMESPACE: external-secrets
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
TEST SUITE: None
NOTES:
external-secrets has been deployed successfully in namespace external-secrets!

In order to begin using ExternalSecrets, you will need to set up a SecretStore
or ClusterSecretStore resource (for example, by creating a 'vault' SecretStore).

More information on the different types of SecretStores and how to configure them
can be found in our Github: https://github.com/external-secrets/external-secrets

>> kubectl get pods -n external-secrets
NAME                                                READY   STATUS    RESTARTS   AGE
external-secrets-9465667bd-gstsr                    1/1     Running   0          46s
external-secrets-cert-controller-7ddc7748fd-8d497   1/1     Running   0          46s
external-secrets-webhook-69bb6f4449-xkb8p           1/1     Running   0          46s
```

### Настройка доступа ESO к Lockbox

Создаем ключ сервисного аккаунта и добавляем его для ESO:

```bash
>> yc iam key create --service-account-name devsecops-sa --output .secrets/devsecops-sa-eso.json
id: ...
service_account_id: ...
created_at: "2026-12-24T08:11:00.970596041Z"
key_algorithm: RSA_2048

>> kubectl create secret generic yc-auth \
     --namespace app \
     --from-file=authorized-key=.secrets/devsecops-sa-eso.json
secret/yc-auth created
```

### Проверка работы ESO

Создаем `k8s/lockbox-secret-store.yaml`, добавив id секрета к референсам, применяем конфиг и проверяем доступ:

```bash
>> kubectl apply -f k8s/lockbox-secret-store.yaml
secretstore.external-secrets.io/yandex-lockbox created
externalsecret.external-secrets.io/db-secrets created

>> kubectl get secretstore -n app
NAME             AGE     STATUS   CAPABILITIES   READY
yandex-lockbox   6m13s   Valid    ReadOnly       True

>> kubectl get externalsecret -n app
NAME         STORETYPE     STORE            REFRESH INTERVAL   STATUS         READY   LAST SYNC
db-secrets   SecretStore   yandex-lockbox   1h                 SecretSynced   True    2m47s

>> kubectl get secrets -n app db-secrets -o yaml
apiVersion: v1
data:
  API_KEY: YXBpLWtleS0xMjM0NS1hYmNkZQ==
  DB_PASSWORD: U2VjdXJlUGFzc3dvcmQxMjMh
kind: Secret
metadata:
  annotations:
    force-sync: "1798100359"
    kubectl.kubernetes.io/last-applied-configuration: |
      {"apiVersion":"external-secrets.io/v1","kind":"ExternalSecret","metadata":{"annotations":{},"name":"db-secrets","namespace":"app"},"spec":{"data":[{"remoteRef":{"key":"e6qqo2bnaf9aea0ob01n","property":"db_password"},"secretKey":"DB_PASSWORD"},{"remoteRef":{"key":"e6qqo2bnaf9aea0ob01n","property":"api_key"},"secretKey":"API_KEY"}],"refreshInterval":"1h","secretStoreRef":{"kind":"SecretStore","name":"yandex-lockbox"},"target":{"creationPolicy":"Owner","name":"db-secrets"}}}
    reconcile.external-secrets.io/data-hash: 595b4264a1c485b0be644f9f98369809224032db06a5522b73347c48
  creationTimestamp: "2026-12-24T08:19:52Z"
  labels:
    reconcile.external-secrets.io/created-by: 31bb876dc452b539142e683d55bfc82e7680d09ba192702cad79a439
    reconcile.external-secrets.io/managed: "true"
  name: db-secrets
  namespace: app
  ownerReferences:
  - apiVersion: external-secrets.io/v1
    blockOwnerDeletion: true
    controller: true
    kind: ExternalSecret
    name: db-secrets
    uid: a1290cad-7509-4701-9197-90300092e42b
  resourceVersion: "98792"
  uid: 7b9b7528-8cad-43c7-abe4-74cfb3bd9e55
type: Opaque

>> kubectl get secret db-secrets -n app -o jsonpath='{.data.DB_PASSWORD}' | base64 -d
SecurePassword123!

>> kubectl describe externalsecret db-secrets -n app
Name:         db-secrets
Namespace:    app
Labels:       <none>
Annotations:  force-sync: 1798100359
API Version:  external-secrets.io/v1
Kind:         ExternalSecret
Metadata:
  Creation Timestamp:  2026-12-24T08:16:06Z
  Finalizers:
    externalsecrets.external-secrets.io/externalsecret-cleanup
  Generation:        1
  Resource Version:  98793
  UID:               a1290cad-7509-4701-9197-90300092e42b
Spec:
  Data:
    Remote Ref:
      Key:       e6qqo2bnaf9aea0ob01n
      Property:  db_password
    Secret Key:  DB_PASSWORD
    Remote Ref:
      Key:           e6qqo2bnaf9aea0ob01n
      Property:      api_key
    Secret Key:      API_KEY
  Refresh Interval:  1h
  Secret Store Ref:
    Kind:  SecretStore
    Name:  yandex-lockbox
  Target:
    Creation Policy:  Owner
    Deletion Policy:  Retain
    Name:             db-secrets
Status:
  Binding:
    Name:  db-secrets
  Conditions:
    Last Transition Time:   2026-12-24T08:19:52Z
    Message:                secret synced
    Reason:                 SecretSynced
    Status:                 True
    Type:                   Ready
  Refresh Time:             2026-12-24T08:19:52Z
  Synced Resource Version:  1-bd2cd106012030b26ae727535d7f017ab89f7c4eca1531a5e9a68343
Events:
  Type     Reason        Age                    From              Message
  ----     ------        ----                   ----              -------
  Warning  UpdateFailed  5m43s (x8 over 7m48s)  external-secrets  could not get secret data from provider
  Normal   Created       4m2s                   external-secrets  secret created
```

![](assets/20261224_125649_image.png)

Секреты доступны внутри кластера через ESO и синхронизируются с LockBox.

### Политики безопасности для IaC

Добавляем кастомные политики для Checkov в директорию `policies` нашей гитлаб ребы, обновляем CI на их использование.

```bash
>> git add .

>> git commit -am "added external checkov policies"

>> git push origin
```

CI не прошел:

![](assets/20261224_113203_image.png)

Исправляем `infra/main.tf` (добавляем в описание ограничение по входящему/исходящему трафику, шифрование диска, избавляемся от захрадкоженных паролей и т.д.).

Для gitleaks потребовалось переписать историю коммитов и исключить коммиты с опубликоваными паролями. Для упрощения жизни создал новую ветку с чистой историей.

Проверяем как среагирует пайплайн:

```bash
>> git add .

>> git commit -am "fixed terraform"

>> git push origin main

>> clean_commit=$(git commit-tree "$(git write-tree)" -m "clean terraform")
>> git branch clean-main "$clean_commit"
>> git log clean-main
commit a0c9d2996e202138e36f3dbf2d3f0a8517657b12 (clean-main)
Author: Галиев Камиль <...>
Date:   Thu Dec 24 12:21:02 2026 +0300

    clean terraform

>> git push -u origin clean-main
```

![](assets/20261224_122642_image.png)

СI прошел все проверки.

### Анализ новых политик

С новыми кастомными политики появились две новые проверки, смотрим репорты не прошедшего CI:


| № | Check ID                | Описание                                                                                                         | Файл                | Рекомендация                                                            | Результат |
| -- | ----------------------- | ------------------------------------------------------------------------------------------------------------------------ | ----------------------- | ----------------------------------------------------------------------------------- | ------------------ |
| 1  | `CKV2_CUSTOM_1`         | No public IP for compute instances                                                                                       | `/infra/main.tf:32–67` | `nat=false`                                                                         | `FAILED`           |
| 2  | `CKV2_CUSTOM_2`         | SSH port should not be open to 0.0.0.0/0                                                                                 | `/infra/main.tf:70–87` | Ограничить доступ к порту при помощи`security group` | `FAILED`           |
| 3  | `CKV_YC_4`              | Ensure compute instance does not have serial console enabled                                                             | `/infra/main.tf:32–67` |                                                                                     | `PASSED`           |
| 4  | `CKV_YC_19`             | Ensure security group does not contain allow-all rules                                                                   | `/infra/main.tf:70–87` |                                                                                     | `PASSED`           |
| 5  | `CKV_YC_2`              | Ensure compute instance does not have public IP                                                                          | `/infra/main.tf:32–67` | Не использовать публичный айпи для машины.      | `FAILED`           |
| 6  | `CKV_YC_11`             | Ensure security group is assigned to network interface                                                                   | `/infra/main.tf:32–67` | Применить к машине security group                                   | `FAILED`           |
| 7  | `hashicorp-tf-password` | Identified a HashiCorp Terraform password field, risking unauthorized infrastructure configuration and security breaches | `infra/main.tf:65`      | Не указывать пароль в конфигурации явно           | `FAILED`           |

1. Какие нарушения были обнаружены Checkov?
   * Наличие у машины публичного айпи
   * SSH порт доступен всем
   * Машина не привязана к созданному security group
2. Какие нарушения были обнаружены Trivy?
   * Никаких, всего 18 пройденных проверок
   * У trivy нет встроенной проверки Яндекс провайдера. Если очень хочется, то только через свои кастомные проверки, а так готовые официальные или комьюнити конфиги для скана не нашел
3. Какие секреты были обнаружены Gitleaks?
   * `main.tf:65` - пароль в метаданных машины
4. Как Yandex Lockbox помогает в безопасном управлении секретами?
   * Lockbox из под капота использует хранение секретов с шифрованием, ограничение по пользователям и версионирование значений
   * Плюс поддерживается ESO, что позволяет синхронизировать и перенаправлять секреты в кубер из безопасного хранилища, храня их отдельно от репозиториев и самого кластера

## Удаление ресурсов

Перед удалением ресурсов мигрируем terraform c s3 обратно на локаль. Перед этим комментим `backend.tf`:

```bash
>> terraform init -migrate-state
- Reusing previous version of yandex-cloud/yandex from the dependency lock file
- Using previously-installed yandex-cloud/yandex v0.270.0

Initializing the backend...
Terraform has detected you're unconfiguring your previously set "s3" backend.
Do you want to copy existing state to the new backend?
  Pre-existing state was found while migrating the previous "s3" backend to the
  newly configured "local" backend. No existing state was found in the newly
  configured "local" backend. Do you want to copy this state to the new "local"
  backend? Enter "yes" to copy and "no" to start with an empty state.

  Enter a value: yes
Successfully unset the backend "s3". Terraform will now operate locally.

Initializing provider plugins found in the state...
- Reusing previous version of yandex-cloud/yandex
- Using previously-installed yandex-cloud/yandex v0.270.0


Terraform has been successfully initialized!

You may now begin working with Terraform. Try running "terraform plan" to see
any changes that are required for your infrastructure. All Terraform commands
should now work.

If you ever set or change modules or backend configuration for Terraform,
rerun this command to reinitialize your working directory. If you forget, other
commands will detect it and remind you to do so if necessary.
```

Перед удалением очищаем бакет. Удаляем ресурсы:

```bash
>> terraform plan -destroy -out destroy.tfplan
...
Plan: 0 to add, 0 to change, 17 to destroy.
...

>> terraform apply destroy.tfplan
...
Destroy complete! Resources: 17 destroyed.

```

Вручную удалем Lockbox:

```bash
>> yc lockbox secret list
...

>> yc lockbox secret delete ...
```
