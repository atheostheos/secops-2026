# Лабораторная работа №5: Мониторинг безопасности и реагирование на инциденты

Репозиторий лабораторной работы - [secops-2026](https://github.com/atheostheos/secops-2026/tree/tasks/task-05/task-05)

## Развертывание инфраструктуры

Для текущего задания достаточно настроек для кластера. Берем кластер и все связанные с ним сущности, создаем ресурсы:

```bach
>> terraform init
...
Terraform has been successfully initialized!
...

>> terraform validate
Success! The configuration is valid.

>> terraform plan -out .tfplan
...
Plan: 8 to add, 0 to change, 0 to destroy.
...

>> terraform apply .tfplan
...
Apply complete! Resources: 8 added, 0 changed, 0 destroyed.
...
```

Подключаемся к кластеру, создаем неймспейсы:

```bash
>> yc managed-kubernetes cluster get-credentials devsecops-cluster --external

>> kubectl get nodes
NAME                        STATUS   ROLES    AGE   VERSION                                                                      
cl12mcgjkn9cn91tkdn2-epyq   Ready    <none>   13m   v1.35.1                                                                      
cl12mcgjkn9cn91tkdn2-ykat   Ready    <none>   13m   v1.35.1
```

Создаем неймспейс:

```bash
>> kubectl create namespace monitoring
namespace/monitoring created
```

## Настройка сбора и централизации логов (Loki + Grafana)

### Установка Grafana Loki Stack

Через helm устанавливаем стек сервисов. Добавил еще дополнительные параметры, так как исходные команды не проходили валидацию, либо стандартные требования запрашивали слишком много ресурсов:

```bash
>> helm repo add grafana https://grafana.github.io/helm-charts
"grafana" has been added to your repositories

>> helm repo update
Hang tight while we grab the latest from your chart repositories...
...Successfully got an update from the "grafana" chart repository
Update Complete. ⎈Happy Helming!⎈

>> helm install loki grafana/loki \
  --namespace monitoring \
  --create-namespace \
  --set deploymentMode=SingleBinary \
  --set loki.auth_enabled=false \
  --set loki.commonConfig.replication_factor=1 \
  --set loki.storage.type=filesystem \
  --set loki.useTestSchema=true \
  --set singleBinary.replicas=1 \
  --set read.replicas=0 \
  --set write.replicas=0 \
  --set backend.replicas=0 \
  --set chunksCache.enabled=false \
  --set resultsCache.enabled=false \
  --wait
(логи после повторного изменения)
Release "loki" has been upgraded. Happy Helming!
NAME: loki
LAST DEPLOYED: Fri Dec 25 14:52:15 2026
NAMESPACE: monitoring
STATUS: deployed
REVISION: 2
DESCRIPTION: Upgrade complete
NOTES:
***********************************************************************
 Welcome to Grafana Loki
 Chart version: 7.8.0
 Loki version: 3.6.21
***********************************************************************

** Please be patient while the chart is being deployed **

Tip:
  Watch the deployment status using the command: kubectl get pods -w --namespace monitoring

If pods are taking too long to schedule make sure pod affinity can be fulfilled in the current cluster.

***********************************************************************
Installed components:
***********************************************************************

* loki

Loki has been deployed as a single binary.
This means a single pod is handling reads and writes. You can scale that pod vertically by adding more CPU and memory resources.

>> helm install promtail grafana/promtail \
  --namespace monitoring \
  --set 'config.clients[0].url=http://loki-gateway.monitoring.svc.cluster.local/loki/api/v1/push' \
  --set resources.requests.cpu=50m \
  --set resources.requests.memory=128Mi \
  --set resources.limits.memory=256Mi \
  --wait
level=WARN msg="this chart is deprecated"
NAME: promtail
LAST DEPLOYED: Fri Dec 25 14:57:15 2026
NAMESPACE: monitoring
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
TEST SUITE: None
NOTES:
***********************************************************************
 Welcome to Grafana Promtail
 Chart version: 6.17.1
 Promtail version: 3.5.1
***********************************************************************

Verify the application is working by running these commands:
* kubectl --namespace monitoring port-forward daemonset/promtail 3101
* curl http://127.0.0.1:3101/metrics

>> helm install grafana grafana/grafana \
  --namespace monitoring \
  --set service.type=ClusterIP \
  --set persistence.enabled=true \
  --set persistence.size=5Gi \
  --set resources.requests.cpu=50m \
  --set resources.requests.memory=256Mi \
  --set resources.limits.memory=512Mi \
  --wait
level=WARN msg="this chart is deprecated"
NAME: grafana
LAST DEPLOYED: Fri Dec 25 14:58:22 2026
NAMESPACE: monitoring
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
NOTES:
1. Get your 'admin' user password by running:

   kubectl get secret --namespace monitoring grafana -o jsonpath="{.data.admin-password}" | base64 --decode ; echo


2. The Grafana server can be accessed via port 80 on the following DNS name from within your cluster:

   grafana.monitoring.svc.cluster.local

   Get the Grafana URL to visit by running these commands in the same shell:
     export POD_NAME=$(kubectl get pods --namespace monitoring -l "app.kubernetes.io/name=grafana,app.kubernetes.io/instance=grafana" -o jsonpath="{.items[0].metadata.name}")
     kubectl --namespace monitoring port-forward $POD_NAME 3000

3. Login with the password from step 1 and the username: admin
```

Проверяем состояние подов:

```bash
>> kubectl get pods -n monitoring
NAME                            READY   STATUS    RESTARTS   AGE
grafana-84545fcb84-z65r4        1/1     Running   0          115s
loki-0                          2/2     Running   0          7m51s
loki-canary-fh75l               1/1     Running   0          13m
loki-canary-mtfkh               1/1     Running   0          13m
loki-gateway-7dbfcfc68d-l99dg   1/1     Running   0          13m
promtail-4kvwp                  1/1     Running   0          3m4s
promtail-sjkfs                  1/1     Running   0          3m4s

>> kubectl logs -n monitoring -l app.kubernetes.io/name=loki --tail=20
...
Querying loki for logs with query: http://loki-gateway.monitoring.svc.cluster.local.:80/loki/api/v1/query_range?...
Querying loki for logs with query: http://loki-gateway.monitoring.svc.cluster.local.:80/loki/api/v1/query_range?...

>> kubectl logs -n monitoring -l app.kubernetes.io/name=promtail --tail=20
... caller=log.go:168 level=info msg="Seeked ... - &{Offset:0 Whence:0}"
... caller=tailer.go:147 component=tailer msg="tail routine: started" path=...
... caller=filetarget.go:343 msg="watching new directory" directory=...
... caller=tailer.go:147 component=tailer msg="tail routine: started" ...
... caller=log.go:168 level=info msg="Seeked ... - &{Offset:0 Whence:0}
```

### Настройка источника данных Loki в Grafana

Получаем доступ к Grafana через port-forward:

```bash
>> kubectl get secret -n monitoring grafana -o jsonpath="{.data.admin-password}" | base64 --decode
...

>> kubectl port-forward -n monitoring svc/grafana 3000:80
Forwarding from 127.0.0.1:3000 -> 3000
Forwarding from [::1]:3000 -> 3000
```

Заходим в Grafana c полученным паролем:

![](assets/20261225_150614_image.png)

### Настройка источника данных Loki в Grafana

Переходим в `Connections -> Data sources -> Add data source`:

![](assets/20261225_150849_image.png)

Добавляем Loki и сохраняем:

![](assets/20261225_151000_image.png)

![](assets/20261225_151011_image.png)

## Создание дашборда

Переходим в Dashboards и создаем новый дашборд:

![](assets/20261225_151049_image.png)

Создаем панель типа Logs с фильтром по неймспейсу `monitoring` :

![](assets/20261225_151251_image.png)

Создаем вторую панель типа `Stat` c запросом `sum(count_over_time({namespace="monitoring"}[5m]))`:

![](assets/20261225_152407_image.png)

Сохраняем дашборд:

![](assets/20261225_152507_image.png)

[Конфиг дашборда](https://github.com/atheostheos/secops-2026/blob/tasks/task-05/task-05/grafana/Security%20Monitoring%20Dashboard-1798207033073.json)

## Интеграция Falco и falcosidekick

Устанавливаем falco и falcosidekick:

```bash
>> helm repo add falcosecurity https://falcosecurity.github.io/charts
"falcosecurity" has been added to your repositories

>> helm repo update
Hang tight while we grab the latest from your chart repositories...
...Successfully got an update from the "falcosecurity" chart repository
...Successfully got an update from the "grafana" chart repository
Update Complete. ⎈Happy Helming!⎈

>> helm install falcosidekick falcosecurity/falcosidekick \
  --namespace monitoring \
  --set config.loki.hostport=http://loki-gateway.monitoring.svc.cluster.local \
  --set config.loki.minimumpriority=warning \
  --wait
NAME: falcosidekick
LAST DEPLOYED: Fri Dec 25 15:35:56 2026
NAMESPACE: monitoring
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
NOTES:
1. Get the URL for Falcosidekick by running these commands:
  kubectl port-forward svc/falcosidekick 2801:2801 --namespace monitoring
  echo "Visit http://127.0.0.1:2801 to use your application"
2. Try to enable Falcosidekick-UI (WebUI) by adding this argument to your command:
  --set webui.enabled=true

>> helm install falco falcosecurity/falco \
  --namespace monitoring \
  --set tty=true \
  --set falco.json_output=true \
  --set falco.http_output.enabled=true \
  --set falco.http_output.url=http://falcosidekick.monitoring.svc.cluster.local:2801/ \
  --set driver.kind=modern_ebpf \
  --wait
NAME: falco
LAST DEPLOYED: Fri Dec 25 15:36:58 2026
NAMESPACE: monitoring
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
TEST SUITE: None
NOTES:
Falco agents are spinning up on each node in your cluster. After a few
seconds, they are going to start monitoring your containers looking for
security issues.

TIP:
You can easily forward Falco events to Slack, Kafka, AWS Lambda and more with falcosidekick.
Full list of outputs: https://github.com/falcosecurity/charts/tree/master/charts/falcosidekick.
You can enable its deployment with `--set falcosidekick.enabled=true` or in your values.yaml.
See: https://github.com/falcosecurity/charts/blob/master/charts/falcosidekick/values.yaml for configuration values.
```

Проверяем состояние подов:

```bash
>> kubectl get pods -n monitoring
NAME                             READY   STATUS    RESTARTS   AGE
falco-28ddd                      2/2     Running   0          6m6s
falco-x62vm                      2/2     Running   0          6m6s
falcosidekick-56474894d8-86n4t   1/1     Running   0          7m8s
falcosidekick-56474894d8-rvp4t   1/1     Running   0          7m8s
...
```

### Кастомные правила Falco

Создаем `falco-values.yaml` с кастомными правилами, применяем их:

```bash
>> helm upgrade falco falcosecurity/falco \
  --namespace monitoring \
  -f falco-values.yaml \
  --set tty=true \
  --set falco.json_output=true \
  --set falco.http_output.enabled=true \
  --set falco.http_output.url=http://falcosidekick.monitoring.svc.cluster.local:2801/ \
  --set driver.kind=modern_ebpf \
  --wait
Release "falco" has been upgraded. Happy Helming!
NAME: falco
LAST DEPLOYED: Fri Dec 25 15:44:41 2026
NAMESPACE: monitoring
STATUS: deployed
REVISION: 2
DESCRIPTION: Upgrade complete
TEST SUITE: None
NOTES:
Falco agents are spinning up on each node in your cluster. After a few
seconds, they are going to start monitoring your containers looking for
security issues.

TIP:
You can easily forward Falco events to Slack, Kafka, AWS Lambda and more with falcosidekick.
Full list of outputs: https://github.com/falcosecurity/charts/tree/master/charts/falcosidekick.
You can enable its deployment with `--set falcosidekick.enabled=true` or in your values.yaml.
See: https://github.com/falcosecurity/charts/blob/master/charts/falcosidekick/values.yaml for configuration values.
```

### Проверка работы Falco

Создаем тестовый под, пробуем прочитать к `/etc/passwd`:

```bash
>> kubectl run test-pod --image=alpine --restart=Never -- /bin/sh -c "while true; do sleep 120; done"
pod/test-pod created

>> kubectl exec -it test-pod -- /bin/sh
/ # cat /etc/passwd
root:x:0:0:root:/root:/bin/sh
bin:x:1:1:bin:/bin:/sbin/nologin
daemon:x:2:2:daemon:/sbin:/sbin/nologin
lp:x:4:7:lp:/var/spool/lpd:/sbin/nologin
sync:x:5:0:sync:/sbin:/bin/sync
shutdown:x:6:0:shutdown:/sbin:/sbin/shutdown
halt:x:7:0:halt:/sbin:/sbin/halt
mail:x:8:12:mail:/var/mail:/sbin/nologin
news:x:9:13:news:/usr/lib/news:/sbin/nologin
uucp:x:10:14:uucp:/var/spool/uucppublic:/sbin/nologin
cron:x:16:16:cron:/var/spool/cron:/sbin/nologin
ftp:x:21:21::/var/lib/ftp:/sbin/nologin
sshd:x:22:22:sshd:/dev/null:/sbin/nologin
games:x:35:35:games:/usr/games:/sbin/nologin
ntp:x:123:123:NTP:/var/empty:/sbin/nologin
guest:x:405:100:guest:/dev/null:/sbin/nologin
nobody:x:65534:65534:nobody:/:/sbin/nologin
/ # exit
```

Проверяем алерты Falco, в логах видим сработавшее кастомное правило:

```bash
>> kubectl logs -n monitoring -l app.kubernetes.io/name=falco --tail=20
...
{
    "priority": "Critical",
    "source": "syscall",
    "output": "12:50:43.723080817: Critical Доступ к чувствительному файлу (user=root file=/etc/passwd command=network_problem ./config/plugin/network_problem.sh) container_id=9fe10aecf55b container_name=node-problem-detector container_image_repository=cr.yandex/crpsjg1coh47p81vh2lc/k8s-addons/node-problem-detector/node-problem-detector container_image_tag=v0.8.21 k8s_pod_name=npd-v0.8.0-bfrpc k8s_ns_name=kube-system",
    "output_fields": {
        "container.name": "node-problem-detector",
        "container.image.tag": "v0.8.21",
        "fd.name": "/etc/passwd",
        "proc.cmdline": "network_problem ./config/plugin/network_problem.sh",
        "k8s.ns.name": "kube-system",
        "k8s.pod.name": "npd-v0.8.0-bfrpc",
        "evt.time": 1798203043723080817,
        "user.name": "root",
        "container.id": "9fe10aecf55b",
        "container.image.repository": "cr.yandex/crpsjg1coh47p81vh2lc/k8s-addons/node-problem-detector/node-problem-detector"
    },
    "time": "2026-12-25T12:50:43.723080817Z",
    "tags": [
        "filesystem"
    ],
    "rule": "Access Sensitive Files",
    "hostname": "cl12mcgjkn9cn91tkdn2-epyq"
}
...
```

Проверяем эти же логи через Grafana:

![](assets/20261225_155516_image.png)

## Автоматическе оповещение и реагирование

В Grafana создаем алерт на наличие привелигированного контейнера.

Переходим в `Alerting -> Alert rules`:

![](assets/20261225_155807_image.png)

Создаем алерт по поиску `Priviliged Container` в логах falco, длительность активности в 1 минуту. Дополнительно указываем папку, evaluation group и кому отправлять алерты:

![](assets/20261225_160002_image.png)

![](assets/20261225_160049_image.png)

![](assets/20261225_160311_image.png)

![](assets/20261225_160319_image.png)

После сохранение алерт перешел в `pending`:

![](assets/20261225_160455_image.png)

Спустя минуту перешел в `firing`:

![](assets/20261225_160601_image.png)

## Создание дашборда для мониторинга инцидентов

Создаем новый дашборд.

Cоздаем панель типа `Logs` для фильтрации критических логов:

![](assets/20261225_160912_image.png)

Создаем панель `Stat` с количеством алертов за последний час c `sum(count_over_time({job="monitoring/falco"}[1h]))`:

![](assets/20261225_161139_image.png)

Создаем панель типа `Table` с логами:

![](assets/20261225_161327_image.png)

Сохраняем дашборд:

![](assets/20261225_161457_image.png)

[Конфиг дашборда](https://github.com/atheostheos/secops-2026/blob/tasks/task-05/task-05/grafana/Security%20Incidents%20Dashboard-1798207041191.json)

## Создание playbook реагирования

Создаем `k8s/response-playbook.yaml`.

Создаем джобу на создание репортов со статистикой:

```bash
>> kubectl apply -f k8s/response-playbook.yaml
serviceaccount/incident-responder created
clusterrole.rbac.authorization.k8s.io/incident-responder created
clusterrolebinding.rbac.authorization.k8s.io/incident-responder created
job.batch/incident-response created
```

Проверяем джобу, получаем наш репорт:

```bash
>> kubectl logs -n monitoring job/incident-response
```

![](assets/20261225_170032_image.png)

## Анализ результатов

В Grafana смотрим логи, фильтровал по созданым кастомным правилам:


| Время              | Правило                         | Pod                     | Действие                                                                                                                        | Серьезность |
| :---------------------- | -------------------------------------- | :---------------------- | --------------------------------------------------------------------------------------------------------------------------------------- | ---------------------- |
| 2026-12-25 15:48:17.568 | Launch Suspicious Process in Container | test-pod                | Запущен под с командой`"sh -c while true; do sleep 120; done"`                                                       | `WARNING`              |
| 2026-12-25 16:21:19.589 | Launch Suspicious Process in Container | incident-response-ng4zl | Джоба собирает информацию, в командах есть`sh` и `curl`                                           | `WARNING`              |
| 2026-12-25 16:37:43.742 | Access Sensitive Files                 | npd-v0.8.0-bfrpc        | Системный под смотрит`/etc/passwd` при выполнении `network_problem ./config/plugin/network_problem.sh` | `CRITICAL`             |
| 2026-12-25 15:48:48.837 | Access Sensitive Files                 | test-pod                | `cat /etc/passwd`                                                                                                                       | `CRITICAL`             |
| 2026-12-25 16:50:15.033 | Privileged Container                   | calico-node-jktk6       | Под запущен от рута                                                                                                     | `CRITICAL`             |
| 2026-12-25 16:50:17.246 | Privileged Container                   | npd-v0.8.0-p6k6h        | Под запущен от рута                                                                                                     | `CRITICAL`             |

Пример фильтра:

```logql
{job="monitoring/falco"}
| json falco_rule="rule", falco_pod=`output_fields["container.name"]`
| falco_rule="Access Sensitive Files"
| falco_pod="test-pod"
```

## Меры по реагированию


| Инцидент                                             | Тип      | Рекомендуемое действие                                                                                                                                                                                                                                       |
| ------------------------------------------------------------ | ----------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Привилегированный контейнер        | Runtime     | Изолировать под с помощью`NetworkPolicy`, применить Pod Security Standards                                                                                                                                                                        |
| Доступ к`/etc/passwd`                                 | Data Access | Проверить целостность файла и выяснить, какой процесс его прочитал. Проверять настройки безопасности подов при развёртывании с помощью политик Kyverno |
| Запуск подозрительного процесса | Runtime     | Проверить команду, родительский процесс и образ контейнера. При подтверждении несанкционированного запуска сохранить журналы и изолировать под       |

1. Как Promtail обеспечивает сбор логов в кластере?
   * На каждой ноде запускается по поду, каждый из которых читает логи рабочих подов/контейнеров. Собранные записи отправляются Локи.
2. Как Falco помогает в обнаружении угроз в реальном времени?
   * На каждой ноде по одному поду Falco, они наблюдают за системными вызовами и проверяют их по созданным нами правилам.
   * Через Falcosidekick все события передаются Локи.
3. Как можно автоматизировать реагирование на инциденты?
   * Grafana поддерживает создание алертов по кастомным фильтрам. Можно настроить отправку алерта по имейлу при его срабатывании.
4. В чем преимущества использования Loki вместо ELK для учебных целей?
   * Эластик, Кибана и Логстеш будут слишком требовательны по ресурсам для учебного кластера. :Р

## Удаление ресурсов

Удаляем созданные ресурсы:

```bash
>> terraform plan -destroy -out destroy.tfplan
...
Plan: 0 to add, 0 to change, 8 to destroy.
...

>> terraform apply destroy.tfplan
...
Apply complete! Resources: 0 added, 0 changed, 8 destroyed.
...
```
