# Домашнее задание № 1. JFrog Artifactory

НИУ ВШЭ · ФКН · Магистратура «Инженерия данных»  
Студент: Попкова Анастасия 

Группа: МИНДА-261

Инфраструктура разработки программного обеспечения · 2026/2027 Модули: 1,2

**Цель работы** — развернуть JFrog Artifactory OSS, опубликовать две версии приложения и проверить целостность артефактов при скачивании и загрузке.

**Среда** — macOS 26.4, Apple Silicon, Docker Engine 29.10.2, Docker Compose 5.8.1, Artifactory OSS 7.161.26, PostgreSQL 16. Для авторизации использован интерактивный ввод пароля через `curl -u admin`.

## 01. Запуск стенда

Из корневого каталога проекта запущены сервисы [Docker Compose](docker-compose.yml). Artifactory подключается к PostgreSQL по адресу `postgres:5432` после успешной проверки готовности базы.

```bash
docker version
ls docker-compose.yml
docker compose --progress quiet up -d
docker compose ps
```

Контрольный вывод `docker compose ps` после инициализации стенда

```text
NAME                   IMAGE                                                   COMMAND                  SERVICE       CREATED         STATUS                   PORTS
artifactory            releases-docker.jfrog.io/jfrog/artifactory-oss:latest   "/usr/local/bin/fips…"   artifactory   5 minutes ago   Up 4 minutes (healthy)   0.0.0.0:8081-8082->8081-8082/tcp, [::]:8081-8082->8081-8082/tcp
artifactory-postgres   postgres:16-alpine                                      "docker-entrypoint.s…"   postgres      5 minutes ago   Up 4 minutes (healthy)   5432/tcp
```

## 02. Проверка готовности

Проверены состояние внутренних сервисов и доступность веб-интерфейса.

```bash
curl -s -w "\nHTTP %{http_code}\n" http://localhost:8082/router/api/v1/system/health
curl -o /dev/null -w "%{http_code}\n" http://localhost:8082/ui/
```

Фрагмент ответа проверки готовности

```text
"node_id": "b42b624208ed",
"state": "HEALTHY",
"message": "OK",
```

```text
HTTP 200
```

Маршрутизатор и все девять сервисов вернули состояние `HEALTHY`. Для `/ui/` получен код `200`.

## 03. Вход и смена пароля

При первом входе под учётной записью `admin` изменён пароль администратора. После завершения мастера настройки открылся раздел **Platform → Artifactory → Packages**.

![Главный экран Artifactory после авторизации](screenshots/task03.png)

## 04. Создание локального репозитория

В разделе **Administration → Repositories** создан локальный репозиторий `myapp-local` формата Generic для размещения архивов приложения.

![Репозиторий myapp-local в списке локальных репозиториев](screenshots/task04.png)

## 05. Проверка репозитория через REST API

```bash
curl -u admin http://localhost:8081/artifactory/api/repositories
```

```json
[
  {
    "key": "example-repo-local",
    "description": "Example artifactory repository",
    "type": "LOCAL",
    "url": "http://localhost:8082/artifactory/example-repo-local",
    "packageType": "Generic"
  },
  {
    "key": "myapp-local",
    "description": "",
    "type": "LOCAL",
    "url": "http://localhost:8082/artifactory/myapp-local",
    "packageType": "Generic"
  }
]
```

Значения `type` и `packageType` подтверждают выбранные параметры репозитория.

## 06. Сборка версии 1.0.0

В каталоге `task06-build-app` созданы программа и файл версии. Содержимое каталога `myapp` упаковано в архив размером 416 байт.

```bash
mkdir myapp
echo "print('hello from myapp')" > myapp/main.py
echo "1.0.0" > myapp/VERSION
COPYFILE_DISABLE=1 tar -czf myapp-1.0.0.tar.gz -C myapp .
tar -tzf myapp-1.0.0.tar.gz
```

```text
./
./VERSION
./main.py
```

## 07. Публикация артефакта

В каталоге `task07-upload` выполнен [upload.sh](task07-upload/upload.sh). Скрипт отправил архив методом PUT.

```bash
cp ../task06-build-app/myapp-1.0.0.tar.gz .
chmod +x upload.sh
./upload.sh
```

Ответ Artifactory

```json
{
  "repo": "myapp-local",
  "path": "/myapp/1.0.0/myapp-1.0.0.tar.gz",
  "created": "2026-12-17T14:45:10.764Z",
  "createdBy": "admin",
  "downloadUri": "http://localhost:8082/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz",
  "mimeType": "application/x-gzip",
  "size": "416",
  "checksums": {
    "sha1": "d0873676d2ff18a249c1517b1aa843ec0eb96a1e",
    "md5": "7001ecb20d3f28a26641224ac2aa0a70",
    "sha256": "d0665ccb726706ec384ef12784cb894cec3a00b74de7a51ec7196ecc6a317778"
  },
  "originalChecksums": {
    "sha256": "d0665ccb726706ec384ef12784cb894cec3a00b74de7a51ec7196ecc6a317778"
  },
  "uri": "http://localhost:8082/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz"
}
```

## 08. Проверка артефакта в интерфейсе

В разделе **Platform → Artifactory → Artifacts** открыт архив версии 1.0.0. Размер файла составил 416 байт, загрузку выполнил пользователь `admin`. SHA-256 в разделе **Checksums** совпала со значением из ответа на PUT.

![Свойства и контрольные суммы архива версии 1.0.0](screenshots/task08.png)

## 09. Скачивание артефакта

В каталоге `task09-download` архив скачан методом GET с сохранением исходного имени.

```bash
curl -u admin -O http://localhost:8081/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz
ls -la myapp-1.0.0.tar.gz
tar -tzf myapp-1.0.0.tar.gz
```

```text
-rw-r--r--  1 anastasiecka  staff  416 17 дек. 17:49 myapp-1.0.0.tar.gz
./
./VERSION
./main.py
```

## 10. Проверка целостности после скачивания

```bash
shasum -a 256 myapp-1.0.0.tar.gz
curl -s -u admin http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz | grep sha256
```

| Источник | SHA-256 |
|---|---|
| Скачанный архив | `d0665ccb726706ec384ef12784cb894cec3a00b74de7a51ec7196ecc6a317778` |
| Storage API | `d0665ccb726706ec384ef12784cb894cec3a00b74de7a51ec7196ecc6a317778` |

Для проверки чувствительности SHA-256 к изменению данных в скачанную копию добавлена строка.

```bash
echo "кусок мусора" >> myapp-1.0.0.tar.gz
shasum -a 256 myapp-1.0.0.tar.gz
```

Получено значение `d6a78b3dbec6d5405ab003ebd105599ed3eb325032090ae20d64f600ad260d07`. После повторного скачивания исходная сумма восстановилась. Сравнение с архивом сборки через `cmp` подтвердило побайтовое совпадение.

```bash
curl -f -u admin -O http://localhost:8081/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz
shasum -a 256 myapp-1.0.0.tar.gz
cmp myapp-1.0.0.tar.gz ../task06-build-app/myapp-1.0.0.tar.gz
```

## 11. Выпуск версии 1.0.1

В каталоге `task06-build-app` обновлены текст программы и номер версии. Для публикации использован отдельный путь, поэтому версия 1.0.0 осталась доступна.

```bash
echo "print('hello from myapp v1.0.1')" > myapp/main.py
echo "1.0.1" > myapp/VERSION
COPYFILE_DISABLE=1 tar -czf myapp-1.0.1.tar.gz -C myapp .
curl -u admin -T myapp-1.0.1.tar.gz \
  http://localhost:8081/artifactory/myapp-local/myapp/1.0.1/myapp-1.0.1.tar.gz
```

Размер нового архива составил 439 байт. Его SHA-256 `6877d3673a4994b2255e7e0f0cd43a929c690c58bfd2d4cafecd184d47f08d58` отличается от суммы версии 1.0.0.

![Дерево репозитория с архивами 1.0.0 и 1.0.1](screenshots/task11.png)

## 12. Метаданные артефакта

Через Storage API запрошены сведения о файле версии 1.0.0 и содержимом каталога `myapp`.

```bash
curl -s -u admin http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz
curl -s -u admin http://localhost:8081/artifactory/api/storage/myapp-local/myapp/
```

Паспорт файла

```json
{
  "repo": "myapp-local",
  "path": "/myapp/1.0.0/myapp-1.0.0.tar.gz",
  "created": "2026-12-17T14:45:10.764Z",
  "createdBy": "admin",
  "lastModified": "2026-12-17T14:45:10.764Z",
  "modifiedBy": "admin",
  "lastUpdated": "2026-12-17T14:45:10.923Z",
  "downloadUri": "http://localhost:8082/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz",
  "mimeType": "application/x-gzip",
  "size": "416",
  "checksums": {
    "sha1": "d0873676d2ff18a249c1517b1aa843ec0eb96a1e",
    "md5": "7001ecb20d3f28a26641224ac2aa0a70",
    "sha256": "d0665ccb726706ec384ef12784cb894cec3a00b74de7a51ec7196ecc6a317778"
  },
  "originalChecksums": {
    "sha256": "d0665ccb726706ec384ef12784cb894cec3a00b74de7a51ec7196ecc6a317778"
  },
  "uri": "http://localhost:8082/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz"
}
```

В ответе на второй запрос массив `children` содержал два каталога — `/1.0.0` и `/1.0.1`.

## 13. Извлечение SHA-256

В [info.sh](task13-pipe/info.sh) реализован конвейер для извлечения значения SHA-256. Поле встречается в блоках `checksums` и `originalChecksums`, поэтому повтор удалён командой `sort -u`.

```bash
curl -s -u admin \
  http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz \
  | grep "sha256" | cut -d'"' -f4 | sort -u
```

Вывод `./info.sh`

```text
d0665ccb726706ec384ef12784cb894cec3a00b74de7a51ec7196ecc6a317778
```

## 14. Проверка SHA-256 при загрузке

В каталоге `task14-checksum` выполнены две загрузки через [checked-upload.sh](task14-checksum/checked-upload.sh). Скрипт передавал значение `SUM` в заголовке `X-Checksum-Sha256`. В обоих случаях использован один и тот же архив.

```bash
cp ../task06-build-app/myapp-1.0.1.tar.gz .
shasum -a 256 myapp-1.0.1.tar.gz
chmod +x checked-upload.sh
./checked-upload.sh
```

| Переданное значение | Ответ | Результат |
|---|---|---|
| SHA-256 архива 1.0.1 | HTTP 201 | Файл принят в каталог `myapp/1.0.1-checked` |
| `0000` при повторном запуске | HTTP 409 | Сервер отклонил загрузку из-за несовпадения сумм |

После отказа проверена контрольная сумма хранящегося файла.

```bash
curl -s -u admin \
  http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.1-checked/myapp-1.0.1.tar.gz \
  | grep sha256 | sort -u
```

```text
"sha256" : "6877d3673a4994b2255e7e0f0cd43a929c690c58bfd2d4cafecd184d47f08d58"
```

Сумма совпала с локальной. В скрипте восстановлено исходное значение `SUM`.

## 15. Поиск артефактов через AQL

Запрос по имени вернул три файла (`total = 3`) в каталогах `myapp/1.0.0`, `myapp/1.0.1` и `myapp/1.0.1-checked`.

```bash
curl -s -u admin -X POST \
  -H "Content-Type: text/plain" \
  -d 'items.find({"repo": "myapp-local", "name": {"$match": "myapp*"}})' \
  http://localhost:8081/artifactory/api/search/aql
```

Для выборки версии 1.0.0 в теле второго POST-запроса использован фильтр по пути.

```text
items.find({"repo": "myapp-local", "path": {"$match": "myapp/1.0.0*"}})
```

Запрос вернул ровно один файл (`total = 1`) — `myapp/1.0.0/myapp-1.0.0.tar.gz` размером 416 байт.

