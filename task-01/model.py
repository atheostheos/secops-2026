from pytm import Actor, Boundary, Data, Dataflow, Datastore, Server, TM

model = TM("Nettu")
model.isOrdered = True

compose = Boundary("Docker Compose")

organizer = Actor("Администратор встречи")
browser = Actor("Участник встречи")
operator = Actor("Инженер")

web = Server("Frontend: Nginx, React, TypeScript, Socket.IO")
api = Server("Сервер: Node.js, TypeScript, Express, Socket.IO, mediasoup (WebRTC)")

mongo = Datastore("MongoDB")
redis = Datastore("Redis")

elastic = Datastore("Elasticsearch")
kibana = Server("Kibana")

for service in (web, api, mongo, redis, elastic, kibana):
    service.inBoundary = compose


def add_interaction(source, destination, name, protocol, port, *, encrypted: bool =False, sensitive: bool =False):
    """
    Add info on how objects interact
    """
    data = Data(name)
    data.isSensitive = sensitive
    label = f"{name} [{protocol} {port}]" if port else name
    connection = Dataflow(source, destination, label)
    connection.data = data
    connection.protocol = protocol
    connection.dstPort = port
    connection.controls.isEncrypted = encrypted


add_interaction(browser, web, "Загрузка веб страницы", "HTTP", 8080)
add_interaction(organizer, api, "Создание встречи и изменение встречи, удаление встречи", "HTTP", 5000, sensitive=True)
add_interaction(browser, api, "Запросы к API и события Socket.IO", "HTTP", 5000, sensitive=True)
add_interaction(browser, api, "Aудио и видео по WebRTC (TCP/UDP 40000–49999)", "DTLS-SRTP", 40000,
     encrypted=True, sensitive=True)
add_interaction(api, mongo, "Данные аккаунтов и встреч", "MongoDB", 27017, sensitive=True)
add_interaction(api, redis, "Обмен событиями Socket.IO", "Redis", 6379, sensitive=True)
add_interaction(api, elastic, "Запись логов", "HTTP", 9200, sensitive=True)
add_interaction(operator, kibana, "Просмотр логов", "HTTP", 5601)
add_interaction(kibana, elastic, "Запросы логов", "HTTP", 9200)

if __name__ == "__main__":
    model.process()
