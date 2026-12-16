# Лабораторная работа №1: Введение в SecOps. Угрозы для облачных и DevOps-сред

Репозиторий лабораторной работы - [secops-2026](https://github.com/atheostheos/secops-2026/tree/tasks/task-01/task-01).

## Инициализация инструментов

Проверяем наличие yandex cli и jq:

```text
... % yc --version
Yandex Cloud CLI 0.193.0 darwin/arm64
... % jq --version
jq-1.7.1-apple
```

Инциализируем CLI аккаунт:

```bash
... ~ % yc init
Welcome! This command will take you through the configuration process.
Pick desired action:
 [1] Re-initialize this profile 'default' with new settings
 [2] Create a new profile
 [3] Switch to and re-initialize existing profile: 'study'
Please enter your numeric choice: 2
Enter profile name. Names start with a lower case letter and contain only lower case letters a-z, digits 0-9, and hyphens '-': secops
Please go to https://oauth.yandex.ru/authorize?response_type=token&client_id=... in order to obtain OAuth token.
 Please enter OAuth token: ...
You have one cloud available: '...' (id = ...). It is going to be used by default.
Please choose folder to use:
 [1] default (id = ...)
 [2] Create a new folder
Please enter your numeric choice: 2
Please enter a folder name: secops
Your current folder has been set to 'secops' (id = ...).
Do you want to configure a default Compute zone? [Y/n] Y
Which zone do you want to use as a profile default?
 [1] ru-central1-a
 [2] ru-central1-b
 [3] ru-central1-d
 [4] ru-central1-e
 [5] ru-central1-f
 [6] ru-central1-k
 [7] Don't set default zone
Please enter your numeric choice: 1
Your profile default Compute zone has been set to 'ru-central1-a'.
```

Проверяем настройки профиля:

```bash
... ~ % yc config list
token: ...
cloud-id: ...
folder-id: ...
compute-default-zone: ru-central1-a
```

Перед созданием ВМ создаем ssh ключ:

```bash
... ~ % ssh-keygen -t ed25519 -C "..." -f ~/.ssh/secops -N ""
Generating public/private ed25519 key pair.

... ~ % ls -la ~/.ssh/secops.pub
-rw-r--r--@ 1 ...  staff  104 Dec  5 17:53 /Users/.../.ssh/secops.pub
```

## Создание виртуальной сети

Проверяем наличие сети:

```bash
... ~ % yc vpc network list
+----+------+
| ID | NAME |
+----+------+
+----+------+
```

Сеть отсутствует, создаем сеть:

```bash
... ~ % yc vpc network create --name default --description "Default network"
id: ...
folder_id: ...
created_at: "2026-12-05T15:26:30Z"
name: default
description: Default network
default_security_group_id: ...
```

Создаем подсеть:

```bash
... ~ % yc vpc subnet create \
--name default-ru-central1-a \
--network-name default \
--zone ru-central1-a \
--range 10.0.1.0/24
id: ...
folder_id: ...
created_at: "2026-12-05T15:30:58Z"
name: default-ru-central1-a
network_id: ...
zone_id: ru-central1-a
v4_cidr_blocks:
  - 10.0.1.0/24
```

Создаем группу безопасности с доступом только по своей зоне:

```bash
... ~ % yc vpc security-group create \
--name lab-sg \
--description "Security group for lab application" \
--network-name default
id: ...
folder_id: ...
created_at: "2026-12-15T10:12:27Z"
name: lab-sg
description: Security group for lab application
network_id: ...
status: ACTIVE

... ~ % APP_PORT=8080

... ~ % MY_IP=$(curl -s ifconfig.me)

... ~ % yc vpc security-group update --id ... \
--rule "direction=ingress,port=${APP_PORT},protocol=tcp,v4-cidrs=${MY_IP}/32" \
--rule "direction=ingress,port=22,protocol=tcp,v4-cidrs=${MY_IP}/32" \
--rule "direction=egress,protocol=any,from-port=0,to-port=65535,v4-cidrs=[0.0.0.0/0]"
id: ...
folder_id: ...
created_at: "2026-12-15T10:12:27Z"
name: lab-sg
description: Security group for lab application
network_id: ...
status: ACTIVE
rules:
  - id: ...
    direction: INGRESS
    ports:
      from_port: "8080"
      to_port: "8080"
    protocol_name: TCP
    protocol_number: "6"
    cidr_blocks:
      v4_cidr_blocks:
        - .../32
  - id: ...
    direction: INGRESS
    ports:
      from_port: "22"
      to_port: "22"
    protocol_name: TCP
    protocol_number: "6"
    cidr_blocks:
      v4_cidr_blocks:
        - .../32
  - id: ...
    direction: EGRESS
    ports:
      to_port: "65535"
    protocol_name: ANY
    protocol_number: "-1"
    cidr_blocks:
      v4_cidr_blocks:
        - 0.0.0.0/0
```

## Создание и подготовка виртуальной машины

Перед созданием виртуальной машины потребовалось поднять квоты на кол-во ядер и суммарный объем памяти в регионе ru-central1-a.

Создаем виртуальную машину, при создании указываем security group и добавляем наш ssh ключ:

```bash
>> ZONE=ru-central1-a

>> IMAGE_ID=$(yc compute image get-latest-from-family ubuntu-2204-lts \
--folder-id standard-images \
--format json | jq -r '.id') || {
echo "Ошибка получения ID образа"
exit 1
}

>> PUBLIC_KEY=$(cat ~/.ssh/secops.pub)

>> SG_ID=$(yc vpc security-group get --name lab-sg --format json | jq -r '.id')

>> PUBLIC_IP=$(yc compute instance create \
--name my-app-vm \
--zone ${ZONE} \
--platform standard-v3 \
--cores 2 \
--memory 4 \
--network-interface subnet-name=default-${ZONE},nat-ip-version=ipv4,security-group-ids=${SG_ID} \
--create-boot-disk type=network-ssd,size=20,image-id=${IMAGE_ID} \
--metadata-from-file user-data=<(echo "#cloud-config
users:
  - name: ubuntu
    sudo: ALL=(ALL) NOPASSWD:ALL
    shell: /bin/bash
    ssh-authorized-keys:
      - ${PUBLIC_KEY}
") \
--format json | jq -r '.network_interfaces[0].primary_v4_address.one_to_one_nat.address')
...1s...6s...12s...17s...22s...27s...33s...38s...done (38s)

>> echo "Публичный IP: ${PUBLIC_IP}"
Публичный IP: ...
```

### Подключение к ВМ и установка Docker

Подключаемся к ВМ:

```bash
>> ssh -i ~/.ssh/secops ubuntu@${PUBLIC_IP}
Welcome to Ubuntu 22.04.5 LTS (GNU/Linux 5.15.0-208-generic x86_64)
...

```

Подключаем apt репозиторий Docker:

```bash
>> sudo apt update

>> sudo apt install ca-certificates curl

>> sudo install -m 0755 -d /etc/apt/keyrings

>> sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc

>> sudo chmod a+r /etc/apt/keyrings/docker.asc

# Add the repository to Apt sources:
>> sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

>> sudo apt update
```

Устанавливаем докер и проверяем работу:

```bash
>> sudo apt install -y docker.io docker-compose-plugin

>> sudo systemctl enable docker
>> sudo systemctl start docker

>> sudo usermod -aG docker ubuntu

>> newgrp docker

>> docker --version
Docker version 29.1.3, build 29.1.3-0ubuntu3~22.04.2

>> docker compose version
Docker Compose version v5.8.1

>> docker ps
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
```

## Запуск приложения

В исходном репозитори Nettu Meet не было компоуза. Сделал форк репы и добавил компоуз для удобного запуска всех компонентов одной коммандой.

Еще для билда сервера добавил архивные репозитории. Решил не поднимать версию исходного образа, чтобы приложение точно запустилось без ошибкок.

```bash
>> git clone https://github.com/atheostheos/nettu-meet
Cloning into 'nettu-meet'...
...

>> cd nettu-meet

>> vim .env

>> docker compose up -d

>> docker compose ps --format "table {{.Service}}\t{{.Status}}\t{{.Ports}}"
SERVICE         STATUS                    PORTS
elasticsearch   Up 21 minutes (healthy)   127.0.0.1:9200->9200/tcp, 9300/tcp
kibana          Up 20 minutes             127.0.0.1:5601->5601/tcp
mongodb         Up 21 minutes (healthy)   127.0.0.1:27017->27017/tcp
redis           Up 21 minutes (healthy)   127.0.0.1:6379->6379/tcp
server          Up 20 minutes
web             Up 9 minutes              0.0.0.0:8080->80/tcp
```

### Проверка доступности

Проверяем доступность сервиса на машине локально и через публичный айпи:

```bash
>> curl -v http://localhost:8080
*   Trying 127.0.0.1:8080...
* Connected to localhost (127.0.0.1) port 8080 (#0)
> GET / HTTP/1.1
> Host: localhost:8080
> User-Agent: curl/7.81.0
> Accept: */*
>
* Mark bundle as not supporting multiuse
< HTTP/1.1 200 OK
< Server: nginx/1.19.0
< Date: Tue, 15 Dec 2026 13:21:36 GMT
< Content-Type: text/html
< Content-Length: 3166
< Last-Modified: Tue, 15 Dec 2026 13:00:06 GMT
< Connection: keep-alive
< ETag: "6b2139d6-c5e"
< Accept-Ranges: bytes
<
<!doctype html>...

>> curl -v http://${PUBLIC_IP}:8080
*   Trying ...:8080...
* Connected to ... (...) port 8080
> GET / HTTP/1.1
> Host: ...:8080
> User-Agent: curl/8.7.1
> Accept: */*
>
* Request completely sent off
< HTTP/1.1 200 OK
< Server: nginx/1.19.0
< Date: Tue, 15 Dec 2026 13:22:27 GMT
< Content-Type: text/html
< Content-Length: 3166
< Last-Modified: Tue, 15 Dec 2026 13:00:06 GMT
< Connection: keep-alive
< ETag: "6b2139d6-c5e"
< Accept-Ranges: bytes
<
* Connection #0 to host ... left intact
<!doctype html>...

```

## Ознакомление с архитектурой приложения

Смотрим веб интерфейс и репозиторий проекта, определяем функциональные возможности.

![](assets/20261215_194238_image.png)

![](assets/20261215_195240_image.png)

![](assets/20261215_195953_image.png)

### Изучение функциональных возможностей

Назначение приложения: веб-приложение с для видеовстреч и интерактивных онлайн-занятий.

Список функций:

- Создание встреч
- Подключение ко встречам
- Во время встречи доступны:
  - аудио и видео
  - демонстрация экрана
  - текстовый чат
  - совместная интерактивная доска
  - обмен файлами
- Создание аккаунта и подтверждение электронной почты

Роли и доступ:

- Aдминистратор создает, изменяет и удаляет встречи
- Гость может войти на встречи, указав свое имя.

API:

- `PUT /api/v1/account` обновляет аккаунт
- `POST /api/v1/meeting` создаёт встречу с авторизацией по ключу аккаунта
- `POST /api/v1/meeting/demo` создаёт демонстрационную встречу
- `GET /api/v1/meeting/{meetingId}` дает информацию по встрече
- `PUT /api/v1/meeting/{meetingId}` изменяет данные встречи (название, время начала и окончания)
- `DELETE /api/v1/meeting/{meetingId}` удаляет встречу

Технологический стек:

- Веб-интерфейс: TypeScript с React, обслуживается Nginx
- Сервер: Node.js, TypeScript и Express
- Socket.IO передаёт события м-у веб-интерфейсом и сервером
- mediasoup обслуживает медиапотоки WebRTC
- MongoDB: хранение бизнес логики
- Redis: обмен событиями Socket.IO
- Elasticsearch: логи
- Kibana: просмотр логов

Документация:

- README описывает возможности приложения и порядок запуска на локалке.

## Диаграмма потоков данных

![Диаграмма потоков данных Nettu Meet](assets/nettu-meet-dfd.png)

[Ссылка на код модели](https://github.com/atheostheos/secops-2026/blob/tasks/task-01/task-01/model.py)

```bash
python model.py --dfd | dot -Tpng -o assets/nettu-meet-dfd.png
```

## Моделирование угроз

Для генерации репорта использовался шаблон из примера в репозитории [PyTM](https://github.com/OWASP/PyTM#creating-a-report).

```bash

python model.py --report pytm-template.md | pandoc -f markdown -t html > report.html

```

[Ссылка на репорт](https://github.com/atheostheos/secops-2026/blob/tasks/task-01/task-01/report.html)

### Таблица угроз STRIDE


| Элемент | Spoofing | Tampering  | Repudiation | Info Disclosure | DoS | Elevation |
| -------------- | -------- | ---------- | ----------- | --------------- | --- | --------- |
| Frontend       | S1       | T1         | —          | I1              | D1  | E1        |
| Server         | S1       | T1, T2, T3 | —          | I2, I3, I4      | D2  | E1        |
| MongoDB        | —       | T2, T4     | R1          | I3              | D3  | E2        |
| Redis          | —       | T2, T4     | R1          | I3              | D3  | E2        |
| Elasticsearch  | —       | T3, T4     | R1          | I4              | D3  | E2        |
| Kibana         | S1       | T3         | —          | I4              | D1  | E1        |

### Описание выявленных угроз

#### S1. Подмена подлинности запроса

- Угроза: подмена субъекта на Frontend, сервере и Kibana (PyTM № 23, № 67, № 123, Principal Spoof + № 74, Exploitation of Trusted Credentials у сервера)
- Тип по STRIDE: Spoofing
- Описание: проверка подлинности запросов. Пример для API - повторное использование раскрытого ключа
- Потенциальный вектор атаки: предъявление чужих действующих учётных данных или ключа там, где сервис принимает их для аутентификации
- Последствия: сервис приписывает запрос владельцу использованных учётных данных и выполняет его в пределах выданных прав

#### T1. Изменение веб-страницы и сообщений API

- Угроза: нарушение целостности HTTP-трафика Frontend и сервера (PyTM № 148, № 153, № 158, Communication Channel Manipulation)
- Тип по STRIDE: Tampering
- Описание: по HTTP передаются сборка Frontend на порту 8080, запросы управления встречами и события Socket.IO на порту 5000
- Потенциальный вектор атаки: изменение запроса или ответа на сетевом пути
- Последствия: подмена содержимого страницы, параметров запроса или событий встречи

#### T2. Изменение данных в каналах MongoDB и Redis

- Угроза: нарушение целостности обмена сервера с MongoDB и Redis (PyTM № 168, № 173, Communication Channel Manipulation)
- Тип по STRIDE: Tampering
- Описание: MongoDB получает запросы к данным аккаунтов и встреч, а Redis передаёт события Socket.IO
- Потенциальный вектор атаки: изменение сообщений при наличии доступа к соответствующему сетевому каналу Docker Compose
- Последствия: изменение передаваемых данных или появление ложных событий встречи

#### T3. Подмена логов при передаче

- Угроза: изменение потока записи, запроса или просмотра логов (PyTM № 178, № 183, № 188, Communication Channel Manipulation)
- Тип по STRIDE: Tampering
- Описание: сервер отправляет записи в Elasticsearch, а Kibana запрашивает и показывает их. В модели соответствующие потоки используют HTTP
- Потенциальный вектор атаки: подмена содержимого HTTP-сообщения на одном из этих участков
- Последствия: в Elasticsearch или в представлении Kibana появляются искажённые данные

#### T4. Изменение записей аудита в хранилищах

- Угроза: нарушение целостности записей аудита MongoDB, Redis и Elasticsearch (PyTM № 92, № 96, № 100, Audit Log Manipulation)
- Тип по STRIDE: Tampering
- Описание: если записи аудита ведутся и доступны для изменения, их содержание можно исказить или удалить
- Потенциальный вектор атаки: изменение записей при наличии доступа на запись к аудиту соответствующего сервиса
- Последствия: в журналах появляются ложные записи или пропуски

#### R1. Потеря возможности подтвердить действие

- Угроза: утрата доказательств после изменения аудита MongoDB, Redis или Elasticsearch (PyTM № 92, № 96, № 100, Audit Log Manipulation)
- Тип по STRIDE: Repudiation
- Описание: записи аудита могут подтверждать, какой клиент выполнил операцию и в какое время. Для этого сценария существенно, что изменённая запись нужна для подтверждения операции
- Потенциальный вектор атаки: удаление или изменение записи, связывающей операцию с клиентом
- Последствия: при оспаривании операции становится трудно подтвердить её источник или время

#### I1. Раскрытие сведений через ответы Frontend

- Угроза: раскрытие сведений о приложении через ошибки и выводимые сообщения (PyTM № 32, Fuzzing and observing application log data/errors for application mapping)
- Тип по STRIDE: Information Disclosure
- Описание: подробные ответы об ошибках могут раскрывать сведения о способе обработки запросов и составе веб-стека
- Потенциальный вектор атаки: наблюдение диагностических данных в ответах Frontend на ошибочные запросы
- Последствия: раскрытие технической информации о веб-интерфейсе

#### I2. Раскрытие содержимого запросов API и Socket.IO

- Угроза: чтение трафика на порту 5000 (PyTM № 152, № 157, Sniffing Attacks)
- Тип по STRIDE: Information Disclosure
- Описание: запросы к API и события Socket.IO передаются по HTTP. В запросах управления встречами могут передаваться ключ API и сведения о встрече
- Потенциальный вектор атаки: наблюдение трафика на доступном участке между клиентом и сервером
- Последствия: раскрытие ключа API или содержимого перехваченных запросов и событий

#### I3. Раскрытие внутреннего трафика MongoDB и Redis

- Угроза: чтение обмена сервера с MongoDB и Redis (PyTM № 167, № 172, Sniffing Attacks)
- Тип по STRIDE: Information Disclosure
- Описание: по этим каналам передаются данные аккаунтов, встреч и событий Socket.IO. Сценарий применим при передаче данных без шифрования
- Потенциальный вектор атаки: наблюдение трафика на участке сети Docker Compose, по которому идут эти соединения
- Последствия: раскрытие данных и событий, попавших в наблюдаемый трафик

#### I4. Раскрытие логов в HTTP-трафике

- Угроза: чтение логов при записи в Elasticsearch, запросах из Kibana или просмотре через Kibana (PyTM № 177, № 182, № 187, Sniffing Attacks)
- Тип по STRIDE: Information Disclosure
- Описание: фрагменты запросов, идентификаторы встреч и диагностические сообщения могут передаваться в составе журналов
- Потенциальный вектор атаки: наблюдение HTTP-трафика на участке записи, запроса или просмотра
- Последствия: раскрытие записей, передававшихся во время наблюдения

#### D1. Перегрузка Frontend или Kibana

- Угроза: исчерпание ресурсов веб-узла потоком запросов (PyTM № 7, № 107, Flooding)
- Тип по STRIDE: Denial of Service
- Описание: Frontend и Kibana принимают HTTP-запросы на портах 8080 и 5601 соответственно. Избыточная нагрузка может занять доступные соединения и вычислительные ресурсы
- Потенциальный вектор атаки: большой объём запросов с источника, которому доступен затронутый сервис
- Последствия: веб-интерфейс или просмотр логов перестаёт отвечать либо отвечает медленно

#### D2. Исчерпание ресурсов сервера

- Угроза: чрезмерное выделение ресурсов на сервере (PyTM № 53, Excessive Allocation)
- Тип по STRIDE: Denial of Service
- Описание: создание новых медиа транспортов расходует процессорное время, сетевой трафик и порты
- Потенциальный вектор атаки: чрезмерное число активных медиаподключений при доступе к соответствующим операциям и недостаточных квотах
- Последствия: сбои новых подключений и ухудшение качества текущих сеансов аудио и видео

#### D3. Исчерпание ресурсов MongoDB, Redis или Elasticsearch

- Угроза: чрезмерное выделение ресурсов в хранилищах (PyTM № 90, № 94, № 98, Excessive Allocation)
- Тип по STRIDE: Denial of Service
- Описание: операции с данными, событиями или индексами расходуют память, процессорное время и дисковое пространство
- Потенциальный вектор атаки: чрезмерная нагрузка на доступное хранилище при недостаточных ограничениях
- Последствия: задержки или сбои при чтении данных встреч, обмене событиями либо приёме и поиске логов

#### E1. Выполнение операций за пределами разрешённой роли

- Угроза: ошибки контроля доступа на Frontend, сервере или в Kibana (PyTM № 33 и № 77, Exploiting Trust in Client, и № 120, Exploiting Incorrectly Configured Access Control Security Levels)
- Тип по STRIDE: Elevation of Privilege
- Описание: ограничение операции в веб интерфейсе зависит от проверки прав на сервере. В Kibana лишние разрешения могут появиться из-за ошибочной настройки роли
- Потенциальный вектор атаки: обращение к привилегированной операции, доступ к которой проверяется только на клиенте или разрешён ошибочной настройкой
- Последствия: операции управления встречами или настройки Kibana становятся доступны из контекста с меньшими правами

#### E2. Получение лишних прав в хранилищах

- Угроза: злоупотребление ошибочно предоставленными привилегиями в MongoDB, Redis или Elasticsearch (PyTM № 89, № 93, № 97, Privilege Abuse)
- Тип по STRIDE: Elevation of Privilege
- Описание: сценарий применим, если полномочия клиента хранилища шире прав, предусмотренных его ролью
- Потенциальный вектор атаки: выполнение операции, которую разрешает избыточная учётная запись или ошибочная настройка контроля доступа
- Последствия: доступ к операциям чтения, записи или администрирования за пределами предусмотренных полномочий

### Количественная оценка угроз с использованием DREAD


| ID | Угроза                                                                                  | Damage | Reproducibility | Exploitability | Affected Users | Discoverability | Итог | Приоритет     | Обоснование                                                                                                                                                                                                                  |
| -- | --------------------------------------------------------------------------------------------- | -----: | --------------: | -------------: | -------------: | --------------: | -------: | ---------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| T1 | Изменение веб-страницы и сообщений API                          |      9 |               8 |              6 |              9 |               9 |      8,2 | Критический | HTTP виден из конфигурации. Для подмены нужен доступ к сетевому пути. Подмена сборки затрагивает клиентов на этом пути                   |
| I2 | Раскрытие содержимого запросов API и Socket.IO                   |      9 |               8 |              6 |              8 |               9 |      8,0 | Критический | HTTP легко обнаружить. Доступ к сетевому пути позволяет читать запросы с ключом API и данными встреч                                                       |
| S1 | Подмена подлинности запроса                                          |      9 |               8 |              6 |              8 |               5 |      7,2 | Критический | Действующий ключ можно использовать повторно. Ущерб ограничен правами связанного аккаунта                                                                |
| D1 | Перегрузка Frontend или Kibana                                                   |      7 |               7 |              6 |              8 |               8 |      7,2 | Критический | Порты веб-сервисов известны. Перегрузка затрагивает клиентов соответствующего сервиса. Фильтрация IP ограничивает доступ        |
| D2 | Исчерпание ресурсов сервера                                          |      8 |               7 |              6 |              9 |               6 |      7,2 | Критический | Нужен доступ к медиаподключениям. Исчерпание общих ресурсов может нарушить связь сразу в нескольких встречах                              |
| E1 | Выполнение операций за пределами разрешённой роли |      9 |               6 |              5 |              8 |               6 |      6,8 | Высокий         | Реализация зависит от конкретной ошибки проверки прав. Последствия включают операции управления встречами или настройки Kibana |
| I3 | Раскрытие внутреннего трафика MongoDB и Redis                     |      8 |               7 |              4 |              8 |               5 |      6,4 | Высокий         | Нужен доступ к внутренней сети. Наблюдаемый трафик может содержать данные нескольких аккаунтов и встреч                                        |
| I4 | Раскрытие логов в HTTP-трафике                                          |      7 |               7 |              5 |              7 |               6 |      6,4 | Высокий         | Чтение возможно при доступе к HTTP-потоку. Объём раскрытия зависит от содержимого логов                                                                           |
| E2 | Получение лишних прав в хранилищах                              |      8 |               7 |              4 |              8 |               5 |      6,4 | Высокий         | Требуются доступ к хранилищу и избыточные разрешения. Повторяемость высокая, пока права действуют                                                   |
| D3 | Исчерпание ресурсов MongoDB, Redis или Elasticsearch                     |      8 |               6 |              4 |              8 |               5 |      6,2 | Высокий         | Нужен доступ к операциям хранилища. Исчерпание ресурсов сказывается на всех зависимых компонентах                                                  |
| T2 | Изменение данных в каналах MongoDB и Redis                            |      8 |               6 |              4 |              7 |               5 |      6,0 | Высокий         | Нужен доступ к внутреннему каналу. Изменение данных или событий может затронуть несколько встреч                                                     |
| T3 | Подмена логов при передаче                                             |      7 |               6 |              4 |              7 |               6 |      6,0 | Высокий         | Для изменения логов нужен доступ к одному из HTTP-потоков. Искажённые записи влияют на расследования                                                   |
| T4 | Изменение записей аудита в хранилищах                        |      7 |               6 |              4 |              7 |               5 |      5,8 | Высокий         | Операции повторяемы при наличии прав записи. Масштаб зависит от доступных журналов                                                                               |
| R1 | Потеря возможности подтвердить действие                   |      6 |               5 |              4 |              6 |               4 |      5,0 | Высокий         | Требуется изменить запись, по которой устанавливается источник операции. Последствия проявляются при разборе инцидента          |
| I1 | Раскрытие сведений через ответы Frontend                          |      4 |               6 |              6 |              4 |               5 |      5,0 | Высокий         | Диагностические данные доступны, если Frontend возвращает подробные ошибки. Ущерб ограничен раскрытием технической информации    |

## Рекомендации по снижению угроз


| Угроза                                                                    | Оценка DREAD | Рекомендуемые меры                                                                                                                                                                                                                                                                                                                                                                    |
| ------------------------------------------------------------------------------- | -----------------: | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| T1. Изменение веб-страницы и сообщений API        |                8,2 | Обслуживать Frontend, API и сигнализацию Socket.IO через HTTPS/WSS. Убрать прямой внешний доступ к HTTP-порту Express после настройки обратного прокси                                                                                                                                                        |
| I2. Раскрытие содержимого запросов API и Socket.IO |                8,0 | Передавать ключ API и события Socket.IO только по защищённым соединениям HTTPS/WSS. Исключить ключи, токены и заголовок авторизации из журналов приложения и прокси                                                                                                             |
| S1. Подмена подлинности запроса                        |                7,2 | Выпускать отдельный ключ API на аккаунт или интеграцию. Хранить ключи в хранилище для секретов, ограничивать их права, отзывать раскрытые ключи и регистрировать операции по идентификатору ключа                                    |
| D1. Перегрузка Frontend или Kibana                                 |                7,2 | Ограничить частоту HTTP-запросов и число одновременных соединений на веб-прокси. Ограничить доступ к Kibana сетью администрирования. Настроить оповещения о росте задержек и ошибок                                                                    |
| D2. Исчерпание ресурсов сервера                        |                7,2 | Ограничить число активных комнат, участников и медиатранспортов. Освобождать неактивные соединения по тайм-ауту. Определить пороги по CPU, сетевому трафику и числу соединений с помощью нагрузочного тестирования |

Приортитеность внедрения:

1. Внедрить HTTPS/WSS и закрыть доступ HTTP(T1, I2)
2. Проверить хранение и ротацию ключей API (S1)
3. Настроить лимиты и проверить поведение приложения под нагрузкой (D1, D2)

## Удаление ресурсов

Удаляем ресурсы после работы:

```bash
>> yc compute instance stop my-app-vm
done (18s)

>> yc compute instance delete my-app-vm
done (21s)

>> SG_ID=$(yc vpc security-group get --name lab-sg --format json | jq -r '.id')

>> yc vpc security-group delete ${SG_ID}

>> yc vpc subnet delete default-ru-central1-a
done (4s)

>> yc vpc network delete default

>> yc compute instance list
+----+------+---------+--------+-------------+-------------+
| ID | NAME | ZONE ID | STATUS | EXTERNAL IP | INTERNAL IP |
+----+------+---------+--------+-------------+-------------+
+----+------+---------+--------+-------------+-------------+

>> yc vpc security-group list
+----+------+-------------+------------+
| ID | NAME | DESCRIPTION | NETWORK-ID |
+----+------+-------------+------------+
+----+------+-------------+------------+
```
