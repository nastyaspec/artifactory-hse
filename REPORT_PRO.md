# Домашнее задание № 1. JFrog Artifactory. Часть 2. Повышенный уровень

НИУ ВШЭ · ФКН · Магистратура «Инженерия данных»

**Цель работы** состоит в том, чтобы автоматизировать публикацию, развертывание и очистку версий приложения, настроить права доступа и проверить перенос артефакта между репозиториями без повторной сборки.

**Среда выполнения** включает macOS 26.4, Apple Silicon, Bash 3.2.57, Docker Engine 29.10.2, Docker Compose 5.8.1, Artifactory OSS 7.161.26, PostgreSQL 16. Использован [стенд базовой части](docker-compose.yml).

Команды приведены для запуска из корня проекта. Адрес REST API задан в переменной оболочки.

```bash
ART=http://localhost:8081/artifactory
```

## 01. Очистка старых версий

В `myapp-local` уже находились версии 1.0.0 и 1.0.1. В отдельной копии приложения собраны и опубликованы версии 1.0.2, 1.0.3 и 1.0.4. Все три запроса PUT вернули HTTP 201. Перед очисткой запрос AQL вернул шесть файлов. Шестым оказался проверочный архив из [задания 14](REPORT.md#14-проверка-sha-256-при-загрузке). Его SHA-256 совпала с суммой версии 1.0.1.

Проверочный архив удален отдельно. Сервер вернул HTTP 204.

```bash
curl -u admin -X DELETE -w "\nHTTP %{http_code}\n" \
  "$ART/myapp-local/myapp/1.0.1-checked/myapp-1.0.1.tar.gz"
./pro01-cleanup/cleanup.sh
```

[cleanup.sh](pro01-cleanup/cleanup.sh) выбирает из ответа Storage API версии формата `X.Y.Z` и сортирует их командой `sort -V`. Если версий больше двух, скрипт передает в `head` число строк `total - KEEP`. После подтверждения удаляются только перечисленные архивы.

```text
Найдено версий: 5, оставляем последние 2
myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz
myapp-local/myapp/1.0.1/myapp-1.0.1.tar.gz
myapp-local/myapp/1.0.2/myapp-1.0.2.tar.gz
Удалить перечисленные архивы? [y/N] y
Удалено: 1.0.0
Удалено: 1.0.1
Удалено: 1.0.2
```

До публикации версии 1.1.0 выполнена повторная проверка содержимого каталога.

```bash
curl -sS -u admin -H "Cache-Control: no-cache" "$ART/api/storage/myapp-local/myapp/"
```

Фрагмент ответа Storage API

```json
"children" : [ {
  "uri" : "/1.0.3",
  "folder" : true
}, {
  "uri" : "/1.0.4",
  "folder" : true
} ]
```

## 02. Публикация приложения

Для [publish.sh](pro02-publish/publish.sh) подготовлена рабочая копия приложения. Каталог `myapp/` исключен из Git. После клонирования проекта его можно создать следующими командами. Перед выпуском каждой следующей версии меняется значение `v` и обновляются оба файла.

```bash
mkdir -p pro02-publish/myapp
v=1.1.0
printf '%s\n' "$v" > pro02-publish/myapp/VERSION
printf "print('hello from myapp v%s')\n" "$v" > pro02-publish/myapp/main.py
```

Скрипт сверяет аргумент с `VERSION`, упаковывает приложение и загружает архив методом PUT. После HTTP 201 скрипт скачивает файл и сравнивает SHA-256. В итоговой версии локальный архив заменяется только после успешной проверки. Для повторного запуска требуется переменная `ART_PASSWORD` из раздела 05.

```bash
(cd pro02-publish && ./publish.sh 1.1.0)
```

```text
Опубликовано: myapp-local/myapp/1.1.0/myapp-1.1.0.tar.gz (HTTP 201)
SHA-256 совпадает: 3705f366d1c567113b867e05bb792e02bc17cb62605eed5d0b3fce3b7d19e768
```

При вводе неверного пароля до перехода на переменную окружения получен отказ. Код завершения проверен командой `echo $?`.

```text
Ошибка публикации: HTTP 401
1
```

## 03. Развертывание последней версии

[deploy.sh](pro03-deploy/deploy.sh) получает список версий через Storage API и выбирает последнюю строку после сортировки `sort -V`. Скачанный архив распаковывается во временный каталог. Перед заменой `deploy/` скрипт сверяет содержимое `VERSION` с выбранной версией.

```bash
./pro03-deploy/deploy.sh
```

```text
Последняя версия: 1.1.0
Развёрнута версия: 1.1.0
```

После обновления рабочей копии до 1.1.1 выполнены публикация и повторное развертывание.

```bash
(cd pro02-publish && ./publish.sh 1.1.1)
./pro03-deploy/deploy.sh
```

```text
Опубликовано: myapp-local/myapp/1.1.1/myapp-1.1.1.tar.gz (HTTP 201)
SHA-256 совпадает: 440f8f1f258b1107b2bb15206008868e97dbb7d045c4fe0e1efbd174f984d164
Последняя версия: 1.1.1
Развёрнута версия: 1.1.1
```

Файлы в `pro03-deploy/deploy/` совпали с рабочей копией версии 1.1.1.

## 04. Права доступа

В разделе **Administration → User Management** создан пользователь `developer`. В разрешении `myapp-dev` для репозитория `myapp-local` ему назначены права **Read** и **Deploy/Cache**. Право **Delete/Overwrite** отключено.

```bash
url="$ART/myapp-local/developer-test/test.txt"
echo "test" > pro04-permissions/test.txt
curl -u developer -T pro04-permissions/test.txt -w "\nHTTP-код: %{http_code}\n" "$url"
curl -u developer -X DELETE -w "\nHTTP-код: %{http_code}\n" "$url"
curl -u admin -X DELETE -w "\nHTTP-код: %{http_code}\n" "$url"
```

| Пользователь | Операция | Результат |
|---|---|---|
| developer | PUT | HTTP 201, файл создан |
| developer | DELETE | HTTP 403, недостаточно прав |
| admin | DELETE | HTTP 204, тестовый файл удален |

Для публикации новых версий CI достаточно прав на чтение и загрузку. Запрет удаления и перезаписи защищает выпущенные версии при ошибке в сценарии сборки или компрометации учетной записи.

## 05. Хранение учетных данных

В [publish.sh](pro02-publish/publish.sh#L17) интерактивный запрос пароля заменен проверкой переменной окружения.

```bash
PASSWORD="${ART_PASSWORD:?Задайте переменную ART_PASSWORD}"
```

После подготовки версии 1.2.0 проверен запуск без переменной.

```bash
(cd pro02-publish && env -u ART_PASSWORD ./publish.sh 1.2.0)
```

```text
./publish.sh: line 17: ART_PASSWORD: Задайте переменную ART_PASSWORD
```

Скрипт завершился с кодом 1 до сборки архива. Затем пароль введен в zsh без отображения на экране.

```zsh
read -rs 'ART_PASSWORD?Пароль admin: '
echo
export ART_PASSWORD
(cd pro02-publish && ./publish.sh 1.2.0)
```

```text
Опубликовано: myapp-local/myapp/1.2.0/myapp-1.2.0.tar.gz (HTTP 201)
SHA-256 совпадает: 3dd2ecc09672f37bbe9340521841912b8f39c0e1feebe5bbf3d4d638a89f8622
```

Для второго способа авторизации создан файл `~/.netrc` с записью для `localhost` и правами `600`. Запрос списка репозиториев выполнен без ввода пароля.

```bash
curl -q -sS -n --noproxy localhost --max-time 8 -w '\nHTTP %{http_code}\n' "$ART/api/repositories"
```

```text
[ {
  "key" : "example-repo-local",
  "description" : "Example artifactory repository",
  "type" : "LOCAL",
  "url" : "http://localhost:8082/artifactory/example-repo-local",
  "packageType" : "Generic"
}, {
  "key" : "myapp-local",
  "description" : "",
  "type" : "LOCAL",
  "url" : "http://localhost:8082/artifactory/myapp-local",
  "packageType" : "Generic"
} ]
HTTP 200
```

Для CI предпочтительна передача пароля из хранилища секретов в переменную окружения на время выполнения шага. Пароль можно менять централизованно. При использовании `.netrc` на диске остается файл с открытым паролем.

## 06. Кеширование зависимостей Maven

Создан удаленный репозиторий `maven-central` типа Maven с адресом `https://repo1.maven.org/maven2`. Через Artifactory дважды запрошен файл `junit-4.13.2.jar`. Время передачи измерено по полю `time_total` утилиты curl.

```bash
for i in 1 2; do
  time curl -q -nfsS --noproxy localhost --max-time 90 -o /dev/null \
    -w "№$i HTTP %{http_code} %{size_download} bytes %{time_total} s\n" \
    "$ART/maven-central/junit/junit/4.13.2/junit-4.13.2.jar"
done
```

| Запрос | HTTP-код | Размер, байт | Время, с |
|---|---:|---:|---:|
| Первый | 200 | 384 581 | 2,955775 |
| Повторный | 200 | 384 581 | 0,025085 |

При повторном запросе время загрузки сократилось примерно в 118 раз. В поле **Repository Path** указан каталог `maven-central-cache`, счетчик **Downloads** равен 2.

![JUnit 4.13.2 в кеше Maven Central после двух загрузок](screenshots/pro06-cache.png)

В Local артефакты публикуют пользователи или системы сборки. Remote получает зависимости из внешнего источника по запросу и сохраняет копии в кеше для последующих обращений.

## 07. Виртуальный репозиторий

Для получения JUnit по единому адресу создан виртуальный репозиторий `myapp-all` типа Maven с источником `maven-central`. Репозитории `myapp-local` и `example-repo-local` имеют тип Generic и в Maven Virtual не включены.

```bash
curl -q -nfsS --noproxy localhost -w '%{stderr}HTTP %{http_code} bytes %{size_download}\n' \
  "$ART/myapp-all/junit/junit/4.13.2/junit-4.13.2.jar" | shasum -a 256
```

```text
HTTP 200 bytes 384581
8e495b634469d64fb8acfa3495a065cbacc8a0fff55ce1e31007be4c16dc57d3  -
```

SHA-256 совпала с суммой файла в кеше из раздела 06.

При запросе конкретного файла по фиксированному пути Artifactory сначала проверяет локальные репозитории, затем кеш удаленных репозиториев и внешние источники. При совпадении пути приоритет имеет локальный файл. Порядок внутри каждой группы задается настройками виртуального репозитория.

При атаке dependency confusion во внешнем источнике публикуют пакет с именем внутренней зависимости. Если сборка выбирает наиболее новую доступную версию, она может получить чужой пакет. Для защиты внутренние пространства имен исключают из поиска во внешних репозиториях и фиксируют версии зависимостей.

## 08. Перенос версии из dev в prod

Созданы два локальных репозитория типа Generic. В `myapp-dev-local` загружен архив версии 1.2.0 из раздела 05. Файл скачан под именем `promo.tar.gz` и побайтово сопоставлен с исходным архивом. После успешного сравнения тот же файл загружен в `myapp-prod-local`.

```bash
(
  set -e
  cd pro08-promotion
  file=myapp/1.2.0/myapp-1.2.0.tar.gz
  src=../pro02-publish/myapp-1.2.0.tar.gz
  curl -nfsS -T "$src" "$ART/myapp-dev-local/$file"
  curl -nfsS -o promo.tar.gz "$ART/myapp-dev-local/$file"
  cmp "$src" promo.tar.gz
  shasum -a 256 promo.tar.gz
  curl -nfsS -T promo.tar.gz "$ART/myapp-prod-local/$file"
)
```

Для PUT в dev получен HTTP 201, для GET из dev получен HTTP 200, для PUT в prod получен HTTP 201. Серверные контрольные суммы запрошены через Storage API.

```bash
curl -n -sS "$ART/api/storage/myapp-{dev,prod}-local/myapp/1.2.0/myapp-1.2.0.tar.gz" \
  | grep -E '"(repo|path|sha256)"' | uniq
```

| Источник | SHA-256 |
|---|---|
| myapp-dev-local | `3dd2ecc09672f37bbe9340521841912b8f39c0e1feebe5bbf3d4d638a89f8622` |
| myapp-prod-local | `3dd2ecc09672f37bbe9340521841912b8f39c0e1feebe5bbf3d4d638a89f8622` |
| promo.tar.gz | `3dd2ecc09672f37bbe9340521841912b8f39c0e1feebe5bbf3d4d638a89f8622` |

При повторной сборке могут измениться зависимости, версия сборщика или метаданные архива. В таком случае результат тестирования в dev относится к другому файлу. Совпадение трех контрольных сумм подтверждает, что в prod перенесен проверенный архив.

## 09. Автоматизация публикации и развертывания

[pipeline.sh](pro09-pipeline/pipeline.sh) запускает `publish.sh` и `deploy.sh` из каталогов соответствующих заданий. После развертывания скрипт сравнивает аргумент запуска с содержимым `pro03-deploy/deploy/VERSION`. При ошибке любого этапа выполнение прекращается.

В рабочей копии из раздела 02 установлена версия 1.3.0. Для авторизации использована переменная `ART_PASSWORD` из раздела 05.

```bash
cd pro09-pipeline
./pipeline.sh 1.3.0
```

```text
=== Этап 1: публикация 1.3.0 ===
Опубликовано: myapp-local/myapp/1.3.0/myapp-1.3.0.tar.gz (HTTP 201)
SHA-256 совпадает: 3910b1d71633538aa3d809ce2cde4a31647c48162fab36e4482b0d44a1aa43f9
=== Этап 2: деплой ===

Последняя версия: 1.3.0
Развёрнута версия: 1.3.0
=== Этап 3: проверка ===
OK: в продуктиве версия 1.3.0
```

Отдельно проверен запуск `./pipeline.sh 9.9.9`. Поскольку архив собирается при публикации, отсутствие готового архива само по себе не вызывает ошибку. Скрипт проверяет номер версии в исходном каталоге до сборки.

```text
=== Этап 1: публикация 9.9.9 ===
Версия 9.9.9 не найдена в myapp/VERSION
```

Код завершения равен 1. Версия 9.9.9 не опубликована, развертывание не запускалось.

## 10. GitHub Actions

В [publish.yml](pro10-ci/publish.yml) описана сборка при push в ветку `main`. На машине `ubuntu-latest` создается каталог `myapp`. Номер запуска `github.run_number` записывается в `VERSION` и используется в имени архива и пути публикации. Адрес сервера, имя пользователя и пароль передаются через GitHub Secrets `ART_URL`, `ART_USER` и `ART_PASSWORD`.

Локально проверены синтаксис YAML, команды Bash и содержимое тестового архива. При имитации HTTP 201 шаг публикации завершился с кодом 0, при HTTP 401 и 500 с кодом 1. Файл оставлен в `pro10-ci/`. Запуск в GitHub Actions на общем стенде не выполнялся.

При локальном запуске результат зависит от установленных утилит, переменных окружения и файлов в рабочем каталоге. В CI код берется из конкретного коммита, а окружение и последовательность шагов описаны в workflow. Журнал запуска позволяет связать результат сборки с коммитом и определить, на каком шаге возникла ошибка.
