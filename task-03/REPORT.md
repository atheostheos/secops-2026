# Лабораторная работа №3: Безопасность контейнеров и оркестрации

Репозиторий лабораторной работы - [secops-2026](https://github.com/atheostheos/secops-2026/tree/tasks/task-03/task-03)

## Развертывание инфраструктуры

Инфраструкутра идентична второй лабораторной работе, поэтому копируем все терраформ конфиги и аналогично настраиваем гитлаб воркера внутри кластера.

```bash
>> terraform init
...
Terraform has been successfully initialized!
...

>> terraform validate
Success! The configuration is valid.

>> terraform plan -out .tfplan
...
Plan: 14 to add, 0 to change, 0 to destroy.
...

>> terraform apply .tfplan
yandex_vpc_network.devsecops-net: Creating...
yandex_container_registry.devsecops-reg: Creating...
yandex_iam_service_account.devsecops-sa: Creating...
yandex_container_registry.devsecops-reg: Creation complete after 2s [id=crp0sg6r8s4no3c6qfm8]
yandex_vpc_network.devsecops-net: Creation complete after 3s [id=enp5dadqldpje3vob3tn]
yandex_vpc_subnet.devsecops-subnet: Creating...
yandex_vpc_security_group.k8s-sg: Creating...
yandex_vpc_subnet.devsecops-subnet: Creation complete after 0s [id=e9bg2u3hjkmn3bohj16b]
yandex_iam_service_account.devsecops-sa: Creation complete after 4s [id=aje9ckvq7ofqq3m7vbm0]
yandex_resourcemanager_folder_iam_binding.k8s-cluster-api: Creating...
yandex_resourcemanager_folder_iam_binding.cr-pusher: Creating...
yandex_resourcemanager_folder_iam_binding.gitlab-admin: Creating...
yandex_resourcemanager_folder_iam_binding.cr-puller: Creating...
yandex_resourcemanager_folder_iam_binding.editor: Creating...
yandex_vpc_security_group.k8s-sg: Creation complete after 2s [id=enpn73qq9n0ra6o12e72]
yandex_resourcemanager_folder_iam_binding.editor: Creation complete after 5s [id=b1g710scg5bajr6673da/editor]
yandex_resourcemanager_folder_iam_binding.gitlab-admin: Creation complete after 7s [id=b1g710scg5bajr6673da/gitlab.admin]
yandex_resourcemanager_folder_iam_binding.cr-pusher: Creation complete after 10s [id=b1g710scg5bajr6673da/container-registry.images.pusher]
yandex_resourcemanager_folder_iam_binding.k8s-cluster-api: Still creating... [00m10s elapsed]
yandex_resourcemanager_folder_iam_binding.cr-puller: Still creating... [00m10s elapsed]
yandex_resourcemanager_folder_iam_binding.k8s-cluster-api: Creation complete after 12s [id=b1g710scg5bajr6673da/k8s.cluster-api.viewer]
yandex_resourcemanager_folder_iam_binding.cr-puller: Creation complete after 15s [id=b1g710scg5bajr6673da/container-registry.images.puller]
yandex_kubernetes_cluster.devsecops-cluster: Creating...
yandex_kubernetes_cluster.devsecops-cluster: Still creating... [00m10s elapsed]
...
yandex_kubernetes_cluster.devsecops-cluster: Creation complete after 8m31s [id=catm54sbpfoal5064lqe]
yandex_kubernetes_node_group.devsecops-nodes: Creating...
yandex_kubernetes_node_group.devsecops-nodes: Still creating... [00m10s elapsed]
...
yandex_kubernetes_node_group.devsecops-nodes: Creation complete after 2m11s [id=cat1gofe06cl4tp8nmcr]
data.yandex_compute_instance_group.k8s_workers: Reading...
data.yandex_compute_instance_group.k8s_workers: Read complete after 1s [id=cl10m4mpdv9ehn68pe79]
yandex_vpc_security_group.gitlab-sg: Creating...
yandex_vpc_security_group.gitlab-sg: Creation complete after 2s [id=enp0jbdf2cgagathbosj]
yandex_gitlab_instance.devsecops-gitlab: Creating...
yandex_gitlab_instance.devsecops-gitlab: Still creating... [00m10s elapsed]
yandex_gitlab_instance.devsecops-gitlab: Creation complete after 19m18s [id=c17vaoes3d5jeuchdsmk]

Apply complete! Resources: 14 added, 0 changed, 0 destroyed.
```

Для гитлаб воркера создаем токен сервисного аккаунта:

```bash
>> yc iam key create --service-account-name devsecops-sa --output .secrets/devsecops-sa.json
id: ...
service_account_id: ...
created_at: "2026-12-22T09:04:30.650448587Z"
key_algorithm: RSA_2048
```

Избавляемся от кред старого кластера. Получаем доступ к новому кластеру, проверяем доступность и создаем пространства имен:

```bash
>> kubectl config delete-context yc-devsecops-cluster
warning: this removed your active context, use "kubectl config use-context" to select a different one
deleted context yc-devsecops-cluster from /.../.kube/config

>> yc managed-kubernetes cluster get-credentials devsecops-cluster --external
Context 'yc-devsecops-cluster' was added as default to kubeconfig '/.../.kube/config'.
Check connection to cluster using 'kubectl cluster-info --kubeconfig /.../.kube/config'.

Note, that authentication depends on 'yc' and its config profile 'secops'.
To access clusters using the Kubernetes API, please use Kubernetes Service Account.

>> kubectl get nodes
NAME                        STATUS   ROLES    AGE     VERSION
cl10m4mpdv9ehn68pe79-ikuc   Ready    <none>   5m15s   v1.35.1
cl10m4mpdv9ehn68pe79-odyq   Ready    <none>   5m22s   v1.35.1
```

Создаем пространства имен:

```bash
>> kubectl create namespace juice-shop
namespace/juice-shop created

>> kubectl create namespace kyverno
namespace/kyverno created

>> kubectl create namespace gitlab-runner
namespace/gitlab-runner created

>> kubectl get namespaces
NAME              STATUS   AGE
default           Active   59m
gitlab-runner     Active   12s
juice-shop        Active   32s
kube-node-lease   Active   59m
kube-public       Active   59m
kube-system       Active   59m
kyverno           Active   24s
yandex-system     Active   59m
```

## Настройка гитлаб

Присоединяем GitLab к security group:

![](assets/20261222_102357_image.png)

### Создание гитлаб раннера

В кластере создаем сервисный аккаунт для гитлаб раннера:

```bash
>> kubectl apply -f k8s/gitlab-deployer-rbac.yaml
serviceaccount/gitlab-deployer created
role.rbac.authorization.k8s.io/gitlab-deployer created
rolebinding.rbac.authorization.k8s.io/gitlab-deployer created
```

В гитлабе получаем токен для раннера, через helm создаем его:

```bash
>> helm repo update gitlab
Hang tight while we grab the latest from your chart repositories...
...Successfully got an update from the "gitlab" chart repository
Update Complete. ⎈Happy Helming!⎈
>> helm upgrade --install gitlab-runner gitlab/gitlab-runner \
  --namespace gitlab-runner \
  --values gitlab-runner-values.yaml \
  --set-string "runnerToken=..." \
  --set-string "gitlabUrl=https://devsecops-gitlab.gitlab.yandexcloud.net" \
  --wait --timeout 5m
Release "gitlab-runner" does not exist. Installing it now.
NAME: gitlab-runner
LAST DEPLOYED: Tue Dec 22 12:41:59 2026
NAMESPACE: gitlab-runner
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
TEST SUITE: None
NOTES:
Your GitLab Runner should now be registered against the GitLab instance reachable at: "https://devsecops-gitlab.gitlab.yandexcloud.net"

Runner namespace "gitlab-runner" was found in runners.config template.
```

Раннер активен:

![](assets/20261222_124405_image.png)

Добавляем переменные среды для CI/CD:

![](assets/20261222_125131_image.png)

## Сканирование контейнерных образов

По аналогии со второй лабораторной работой создаем гитлаб аккаунт, переносим репу juice shop:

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

Добавляем наш новый CI/CD, обновляем контейнер, убираем CI исходной репы:

[Ссылка на .gitlab-ci.yml](https://github.com/atheostheos/secops-2026/blob/tasks/task-03/task-03/.gitlab-ci.yml)

```bash
>> git commit -am "updated ci/cd & dockerfile"

>> git push origin
Total 5 (delta 2), reused 0 (delta 0), pack-reused 0 (from 0)
To https://devsecops-gitlab.gitlab.yandexcloud.net/devsecops/juice-shop-devsecops.git
   2ce4a9b3f..cbebd3ba2  devsecops-lab -> devsecops-lab
```

После дополнительных измненений пайплайн работает. Trivy нашел более 5-и HIGH узявимостей и заблокировал деплой:

![](assets/20261222_131353_image.png)

![](assets/20261222_131517_image.png)

### Анализ результатов сканирования

Пайплайн сохранил [артефакт с результатом сканирования](https://github.com/atheostheos/secops-2026/blob/tasks/task-03/task-03/reports/gl-container-scanning-report.json), скачиваем его и смотрим какие были найдены уязвимости. Первые 10 уязвимостей в репорте у libc6, поэтому для таблицы взял их произвольно из списка:


| № | CVE ID           | Пакет           | Версия | Серьезность | Описание                                                                                                                                                                                                                                                                                                                                             | Рекомендация              |
| -- | ---------------- | -------------------- | ------------ | ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------- |
| 1  | CVE-2022-25881   | http-cache-semantics | 3.8.1        | High                   | This affects versions of the package http-cache-semantics before 4.1.1. The issue can be exploited via malicious request header values sent to a server, when that server reads the cache policy from the request using this library.                                                                                                                        | Upgrade http-cache-semantics to 4.1.1 |
| 2  | CVE-2021-23337   | lodash               | 2.4.2        | High                   | Lodash versions prior to 4.17.21 are vulnerable to Command Injection via the template function.                                                                                                                                                                                                                                                              | Upgrade lodash to 4.17.21             |
| 3  | CVE-2017-18214   | moment               | 2.0.0        | High                   | The moment module before 2.19.3 for Node.js is prone to a regular expression denial of service via a crafted date string, a different vulnerability than CVE-2016-4055.                                                                                                                                                                                      | Upgrade moment to 2.19.3              |
| 4  | CVE-2022-25887   | sanitize-html        | 1.4.2        | High                   | The package sanitize-html before 2.7.1 are vulnerable to Regular Expression Denial of Service (ReDoS) due to insecure global regular expression replacement logic of HTML comment removal.                                                                                                                                                                   | Upgrade sanitize-html to 2.7.1        |
| 5  | CVE-2016-1000237 | sanitize-html        | 1.4.2        | Medium                 | sanitize-html before 1.4.3 has XSS.                                                                                                                                                                                                                                                                                                                          | Upgrade sanitize-html to >=1.4.3      |
| 6  | CVE-2017-16016   | sanitize-html        | 1.4.2        | Medium                 | Sanitize-html is a library for scrubbing html input of malicious values. Versions 1.11.1 and below are vulnerable to cross site scripting (XSS) in certain scenarios: If allowed at least one nonTextTags, the result is a potential XSS vulnerability.                                                                                                      | Upgrade sanitize-html to 1.11.4       |
| 7  | CVE-2026-2359    | multer               | 1.4.5-lts.2  | High                   | Multer is a node.js middleware for handling`multipart/form-data`. A vulnerability in Multer prior to version 2.1.0 allows an attacker to trigger a Denial of Service (DoS) by dropping connection during file upload, potentially causing resource exhaustion. Users should upgrade to version 2.1.0 to receive a patch. No known workarounds are available. | Upgrade multer to 2.1.0               |
| 8  | CVE-2026-3304    | multer               | 1.4.5-lts.2  | High                   | Multer is a node.js middleware for handling`multipart/form-data`. A vulnerability in Multer prior to version 2.1.0 allows an attacker to trigger a Denial of Service (DoS) by sending malformed requests, potentially causing resource exhaustion. Users should upgrade to version 2.1.0 to receive a patch. No known workarounds are available.             | Upgrade multer to 2.1.0               |
| 9  | CVE-2026-3520    | multer               | 1.4.5-lts.2  | High                   | Multer is a node.js middleware for handling`multipart/form-data`. A vulnerability in Multer prior to version 2.1.1 allows an attacker to trigger a Denial of Service (DoS) by sending malformed requests, potentially causing stack overflow. Users should upgrade to version 2.1.1 to receive a patch. No known workarounds are available.                  | Upgrade multer to 2.1.1               |
| 10 | CVE-2026-45736   | ws                   | 8.17.1       | Medium                 | ws is an open source WebSocket client and server for Node.js. Prior to 8.20.1, the websocket.close() implementation is vulnerable to uninitialized memory disclosure when a TypedArray is passed as the reason argument. This vulnerability is fixed in 8.20.1.                                                                                              | Upgrade ws to 8.20.1                  |

## Pod Security Standards (PSA) и Network Policies

### Настройка PSA для namespace `juice-shop`

Создаем `/k8s/pas-juice-shop.yaml`, применяем его и смотрим конфигурацию:

```bash
>> kubectl apply -f k8s/psa-juice-shop.yaml
Warning: resource namespaces/juice-shop is missing the kubectl.kubernetes.io/last-applied-configuration annotation which is required by kubectl apply. kubectl apply should only be used on resources created declaratively by either kubectl create --save-config or kubectl apply. The missing annotation will be patched automatically.
namespace/juice-shop configured

>> kubectl describe ns juice-shop | grep pod-security
              pod-security.kubernetes.io/audit=restricted
              pod-security.kubernetes.io/enforce=restricted
              pod-security.kubernetes.io/warn=restricted
```

### Создание и диагностика Network Policies

Создаем `k8s/network-policies.yaml` и применяем его:

```bash
>> kubectl apply -f k8s/network-policies.yaml
networkpolicy.networking.k8s.io/default-deny-all created
networkpolicy.networking.k8s.io/allow-dns-egress created
networkpolicy.networking.k8s.io/allow-juice-shop-ingress created
networkpolicy.networking.k8s.io/allow-juice-shop-egress created
```

Проверяем изменения:

```bash
>> kubectl get networkpolicies -n juice-shop
NAME                       POD-SELECTOR     AGE
allow-dns-egress           <none>           58s
allow-juice-shop-egress    app=juice-shop   58s
allow-juice-shop-ingress   app=juice-shop   58s
default-deny-all           <none>           59s
```

Для проверки доступности в CI убираем кволити гейт по уязвимостям, чтобы прошел деплой сервиса.

![](assets/20261222_164530_image.png)

Проверка доступности изнутри кластера, новая политика запрещает создание такого пода:

```bash
>> kubectl run test-curl --image=curlimages/curl -it --rm --restart=Never -n juice-shop -- curl -m 3 http://juice-shop.juice-shop.svc.cluster.local:3000
Error from server (Forbidden): pods "test-curl" is forbidden: 
violates PodSecurity "restricted:latest": allowPrivilegeEscalation != false 
(container "test-curl" must set securityContext.allowPrivilegeEscalation=false), 
unrestricted capabilities (container "test-curl" must set securityContext.capabilities.drop=["ALL"]), 
runAsNonRoot != true (pod or container "test-curl" must set securityContext.runAsNonRoot=true), 
seccompProfile (pod or container "test-curl" must set
securityContext.seccompProfile.type to "RuntimeDefault" or "Localhost")
```

Запрос из другого неймспейса:

```bash
>> kubectl run test-curl --image=curlimages/curl -it --rm --restart=Never -n default -- curl -m 3 http://juice-shop.juice-shop.svc.cluster.local

<!--
  ~ Copyright (c) 2014-2026 Bjoern Kimminich & the OWASP Juice Shop contributors.
  ~ SPDX-License-Identifier: MIT
  -->

<!doctype html>
...
</html>
pod "test-curl" deleted from default namespace
```

Извне сервис доступен

![](assets/20261222_165640_image.png)

## Kyverno

Устанавливаем kyverno (для поддержки v1 policy опустил версию до 3.9.2):

```bash
>> helm repo add kyverno https://kyverno.github.io/kyverno/
"kyverno" has been added to your repositories

>> helm repo update
Hang tight while we grab the latest from your chart repositories...
...Successfully got an update from the "kyverno" chart repository
...Successfully got an update from the "defectdojo" chart repository
...Successfully got an update from the "gitlab" chart repository
Update Complete. ⎈Happy Helming!⎈

>> helm install kyverno kyverno/kyverno \
  --version 3.9.2 \
  --namespace kyverno \
  --set admissionController.replicas=1 \
  --set backgroundController.replicas=1 \
  --set cleanupController.replicas=1 \
  --set reportsController.replicas=1 \
  --wait --timeout 5m
NAME: kyverno
LAST DEPLOYED: Tue Dec 22 17:58:17 2026
NAMESPACE: kyverno
STATUS: deployed
REVISION: 2
DESCRIPTION: Upgrade complete
NOTES:
Chart version: 3.9.2
Kyverno version: v1.19.2

Thank you for installing kyverno! Your release is named kyverno.

The following components have been installed in your cluster:
- CRDs
- Admission controller
- Reports controller
- Cleanup controller
- Background controller


⚠️  WARNING: Setting the admission controller replica count below 2 means Kyverno is not running in high availability mode.


⚠️  WARNING: PolicyExceptions are disabled by default. To enable them, set '--enablePolicyException' to true.
⚠️  WARNING: The legacy kyverno.io policy types are deprecated and will be removed in a future release. Migrate to their policies.kyverno.io replacements:
    - ClusterPolicy / Policy → ValidatingPolicy, MutatingPolicy, GeneratingPolicy, ImageValidatingPolicy (and their namespaced variants)
    - ClusterCleanupPolicy / CleanupPolicy → DeletingPolicy / NamespacedDeletingPolicy
    - PolicyException (kyverno.io) → PolicyException (policies.kyverno.io)
    See https://kyverno.io/docs/guides/migration-to-cel/ for the migration guide.

💡 Note: There is a trade-off when deciding which approach to take regarding Namespace exclusions. Please see the documentation at https://kyverno.io/docs/installation/#security-vs-operability to understand the risks.

>> kubectl get pods -n kyverno
NAME                                            READY   STATUS      RESTARTS   AGE
kyverno-admission-controller-74ccfb6869-p56bd   1/1     Running     0          95s
kyverno-background-controller-54478495f-zpdqs   1/1     Running     0          95s
kyverno-cleanup-controller-597f6857c4-lbnv8     1/1     Running     0          95s
kyverno-reports-controller-86cbfc5499-zn9bq     1/1     Running     0          95s
```

### Создание и применение политик

Создаем и применяем `k8s/kyverno-policies.yaml` :

```bash
>> kubectl apply -f k8s/kyverno-policies.yaml
Warning: kyverno.io/v1 ClusterPolicy is deprecated and will be removed in a future release; migrate to ValidatingPolicy, MutatingPolicy, GeneratingPolicy or ImageValidatingPolicy (policies.kyverno.io), see https://kyverno.io/docs/guides/migration-to-cel/
clusterpolicy.kyverno.io/disallow-privileged-containers created
clusterpolicy.kyverno.io/require-run-as-nonroot created
clusterpolicy.kyverno.io/auto-add-nonroot created
clusterpolicy.kyverno.io/disallow-hostpath created
clusterpolicy.kyverno.io/disallow-hostnetwork created

>> kubectl get clusterpolicy
NAME                             ADMISSION   BACKGROUND   READY   AGE   MESSAGE
auto-add-nonroot                 true        true         True    15s   Ready
disallow-hostnetwork             true        true         True    15s   Ready
disallow-hostpath                true        true         True    15s   Ready
disallow-privileged-containers   true        true         True    16s   Ready
require-run-as-nonroot           true        true         True    15s   Ready

>> kubectl get policyreport -A
NAMESPACE       NAME                                   KIND         NAME                                                 PASS   FAIL   WARN   ERROR   SKIP   AGE
gitlab-runner   1097b418-5b7d-4129-bb71-fd16b6d0efe7   ReplicaSet   gitlab-runner-747bdfffbc                             4      0      0      0       0      62m
gitlab-runner   a5150a8d-20d7-4470-9608-536d5d9ce16e   Deployment   gitlab-runner                                        4      0      0      0       0      62m
gitlab-runner   bd5dc957-ce75-44fc-bcda-f923893c069e   Pod          gitlab-runner-747bdfffbc-sr4v4                       4      0      0      0       0      62m
juice-shop      105c96c4-65d3-4b3f-8ca5-6b19f985b5ac   ReplicaSet   juice-shop-794f96486                                 4      0      0      0       0      62m
juice-shop      9b107aba-ed61-478e-8c01-7ab13683d242   Deployment   juice-shop                                           3      1      0      0       0      62m
juice-shop      c8baa2e8-0c8d-41bc-8ca4-16549f53efb4   Pod          juice-shop-59b8fb7bcc-lr7jz                          3      1      0      0       0      62m
juice-shop      fda5abf6-29d2-490f-808b-e1f134e6ce34   ReplicaSet   juice-shop-59b8fb7bcc                                3      1      0      0       0      62m
```

![](assets/20261222_193152_image.png)

![](assets/20261222_193221_image.png)

Тестируем создание привилегированного пода. Заранее избавился от ограничений неймспейса чтобы убедиться в правилах kyverno, так же указал `failureAction: Enforce` для проверки привилегий, чтобы действие было остановлено. Создание пода прервано:

```bash
>> kubectl create -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: test-privileged
  namespace: juice-shop
spec:
  containers:
    - name: test
      image: nginx
      securityContext:
        privileged: true
EOF
Error from server: error when creating "STDIN": admission webhook "validate.kyverno.svc-fail" denied the request:

resource Pod/juice-shop/test-privileged was blocked due to the following policies

disallow-privileged-containers:
  validate-privileged: 'validation error: Privileged containers are not allowed. rule validate-privileged failed at path /spec/containers/0/securityContext/privileged/'

>> kubectl logs -n kyverno -l app.kubernetes.io/component=admission-controller --tail=50
...
2026-12-22T15:57:23Z TRC github.com/kyverno/kyverno/pkg/webhooks/utils/block.go:30 > 
blocking admission request URLParams= action=validate 
clusterroles=["cluster-admin","system:basic-user","system:discovery","system:public-info-viewer"] 
gvk="/v1, Kind=Pod" gvr="/v1, Resource=pods" kind=Pod logger=webhooks/resource/validate name=test-privileged 
namespace=juice-shop operation=CREATE policy=disallow-privileged-containers resource=juice-shop/Pod/test-privileged resource.gvk="/v1, Kind=Pod" roles=[]
...
```

## Анализ эффективности политик безопасности

1. Какие политики Kyverno заблокировали бы небезопасные Pod-ы? (если указать `failureAction: Enforce`)
   - `disallow-privileged-containers` - ограничение запуска с высокими привелегиями
   - `require-run-as-nonroot` - ограничение по запуску от рута
   - `disallow-hostpath` - запрещает тома hostPath, чтобы ограничить возможность доступа к файловой системе ноды
   - `disallow-hostnetwork` - запрещает использовать сетевое пространство нод
2. Какие политики автоматически исправляют конфигурации (мутация)?
   - `auto-add-nonroot` - автоматическая замена на нон-рут юзера
3. Как Network Policies ограничивают доступ между подами?
   - `default-deny-all` - полное ограничение трафика, следующие политики уже добавляют конкретный трафик
   - `allow-dns-egress` - разрешение подам в неймспейсе juice-shop отправлять dns запросы в kybe-system на порт 53
   - `allow-juice-shop-ingress` - разрешение обращения других подов к поду с меткой `app: juice-shop` по TCP/3000
   - `allow-juice-shop-egress` - разрешает сервису juice shop отправлять запросы во вне на TCP/80 и TCP/443
4. Какие уязвимости были обнаружены в образе Juice Shop?
   - Всего уязвимостей: 283
     - Critical: 12
     - High: 130
     - Low: 34
     - Medium: 107
   - Проанилизрованных пакетов: 41
5. Какие меры предложены для устранения выявленных уязвимостей?
   - В основном апгрейды пакетов до более новых версий

## Удаление ресурсов

Заранее удаляем образы контейнеров в реестре.

```bash
>> helm uninstall kyverno -n kyverno
These resources were kept due to the resource policy:
[ConfigMap] kyverno

release "kyverno" uninstalled

>> terraform destroy
...
Plan: 0 to add, 0 to change, 14 to destroy.
...
Destroy complete! Resources: 14 destroyed.
```
