# Лабораторийн ажил №13 - Prometheus, Grafana ашиглан хяналтын самбар байгуулах

Хичээл: Программ хангамж хөгжүүлэлтийн процесс (14-р долоо хоног)\
Төсөл: СӨХ-ийн сууц, машин, зогсоолын бүртгэлийн систем\
Баг: Д.Ууганбаяр (Product Owner), Ц.Номунзаяа (Scrum Master)\
Repository: <https://github.com/Uuganaaa12/suh-burtgel>

## 1. Зорилго

- Prometheus, Grafana-г Docker Compose ашиглан локал ажиллуулах.
- Аппликейшнаас metrics цуглуулж Prometheus-т холбох.
- Grafana dashboard бүтээж, metrics-ийг дүрслэн харуулах, alert тохируулах.

## 2. Аппад `/metrics` нэмэх

Лаб 8-ын FastAPI аппад `prometheus_client` санг ашиглан `/metrics` endpoint нэмж, image-ийг `suh-app:1.2` болгов. Апп гурван хэмжүүр өгнө:

| Хэмжүүр | Төрөл | Утга |
|---|---|---|
| `suh_http_requests_total{method, route, status}` | Counter | Хүсэлтийн тоо |
| `suh_http_request_duration_seconds{method, route}` | Histogram | Хариу өгөх хугацаа (p50, p95-ыг Grafana тооцно) |
| `suh_parking_queue_length`, `suh_parking_free_spaces` | Gauge | Зогсоолын дараалал, сул зогсоол (ФШ-12, ФШ-15) |

Сонголтын үндэслэл:

- **Маршрутыг загвараар нь тэмдэглэв** (`/app/cars/{car_id}`), бодит URL-аар (`/app/cars/17`) биш. Бодит URL-аар бол машин бүр шинэ цуваа үүсгэж Prometheus-ийн санах ойг дүүргэнэ (high cardinality).
- **Хугацааг Histogram-аар хэмжив**, Summary биш. Histogram-ын bucket-уудыг Prometheus нэгтгэж p95-ыг хүссэн хугацаагаар тооцдог, Summary апп дотроо тооцох тул олон instance-ийг нэгтгэх боломжгүй.
- **Бизнесийн хэмжүүр нэмэв.** HTTP хэмжүүр системийн техникийн байдлыг, дарааллын урт нь хэрэглэгчийн мэдрэх байдлыг харуулна (зогсоолын хүлээлт уртсаж байна уу).

Шалгах тест (`tests/test_metrics.py`): маршрут загвараар тоологдох, бизнесийн хэмжүүр өгөгдлийн сангаас уншигдах, `/metrics` өөрөө тоологдохгүй байх. Аппын тест SQLite дээр 90 тэнцсэн, PostgreSQL шаарддаг зэрэгцээ гүйлгээний 4 тест алгасагдсан.

![/metrics](img/lab13-app-metrics.png)

## 3. Docker Compose

`docker-compose.yml` гурван сервистэй: `app` (suh-app:1.2, 8080), `prometheus` (prom/prometheus:v3.1.0, 9090), `grafana` (grafana/grafana:11.4.0, 3001). Тохиргоо `monitoring/` хавтсанд:

| Файл | Үүрэг |
|---|---|
| `monitoring/prometheus.yml` | `app:8000/metrics`-ийг 5 секунд тутам scrape хийнэ |
| `monitoring/alerts.yml` | Alert дүрэм |
| `monitoring/grafana/provisioning/` | Prometheus data source, dashboard-ыг автоматаар нэмнэ |
| `monitoring/grafana/dashboards/suh.json` | Dashboard |
| `monitoring/load.sh` | Хиймэл ачаалал |

```sh
docker build -t suh-app:1.2 .     # аппын хавтсанд (Лаб 8)
docker-compose up -d              # эсвэл docker compose up -d
```

- **Data source, dashboard-ыг файлаар (provisioning) нэмэв**, Grafana UI-аар гараар биш. Ингэснээр `docker-compose up` хийхэд бүх зүйл автоматаар үүсч, git-д хадгалагдана.
- **Scrape хугацаа 5 секунд.** Prometheus-ийн анхдагч 1 минут нь лабын богино ачааллыг харуулахад хэт урт. Жинхэнэ орчинд 15-30 секунд хангалттай.
- Манай компьютерт 3001 портыг өөр програм эзэлсэн тул `GRAFANA_PORT=3300 docker-compose up -d` гэж өөр порт өгөх боломжтой болгов.

## 4. Prometheus дээр шалгах

`localhost:9090/targets`-д `suh-app` target `UP` байна.

![Prometheus target](img/lab13-prometheus-targets.png)

![Prometheus query](img/lab13-prometheus-query.png)

## 5. Grafana dashboard

«СӨХ бүртгэл: хяналтын самбар» 5 panel-тэй, 5 секунд тутам шинэчлэгдэнэ:

1. Хүсэлт / секунд, маршрутаар (`sum by (route) (rate(suh_http_requests_total[1m]))`)
2. Хариу өгөх хугацаа p95, p50 (`histogram_quantile(0.95, ...)`)
3. Хариуны код / секунд (200, 303, 404)
4. Зогсоолын дараалал
5. Сул зогсоол

`monitoring/load.sh` оршин суугчаар нэвтэрч `/app`, `/app/parking`, `/app/invoices`, `/app/cars`, `/login`, байхгүй `/nope` хуудсуудыг зэрэг дуудна. Ачаалал эхлэхэд график real-time өсөж, 404 код ялгарч харагдсан:

![Grafana dashboard](img/lab13-grafana-dashboard.png)

## 6. Alert

```yaml
- alert: SuhHighRequestRate
  expr: sum(rate(suh_http_requests_total[1m])) > 5
  for: 30s
```

Секундэд 5-аас олон хүсэлт 30 секунд үргэлжилбэл дохиолно. 200 айлтай хотхонд энэ нь хэвийн бус ачаалал (бот, давтан оролдлого) гэсэн үг. Ачааллын үед секундэд 136 хүсэлт хүрч alert `FIRING` болсон:

![Alert firing](img/lab13-prometheus-alert-firing.png)

Alert-ыг Prometheus-ийн дүрмээр тодорхойлов, Grafana alert биш. Дүрэм нь `alerts.yml` файлд git-д хадгалагдаж, Grafana унасан ч Prometheus үнэлсээр байна.

## 7. Сул тал, сайжруулах зүйл

- Alert одоогоор зөвхөн Prometheus UI-д харагдана. Alertmanager нэмж и-мэйл, Telegram руу илгээх хэрэгтэй.
- `/metrics` нэвтрэлтгүй нээлттэй. Жинхэнэ орчинд зөвхөн дотоод сүлжээнд эсвэл reverse proxy-гоор хаана.
- Апп дотор SQLite ашигладаг (Лаб 8) тул контейнер дахин асахад дараалал жишээ өгөгдлөөрөө эхэлнэ.
