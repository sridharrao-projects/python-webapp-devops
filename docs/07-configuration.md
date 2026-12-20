# 7. Configuration

The application has one configuration file format, `.env`, and the same image
runs everywhere. What differs between the laptop and the server is only the
values in each machine's `.env`. The template is `.env.example` in the
repository; real `.env` files are never committed (`.gitignore`).

| Machine | File |
|---|---|
| Laptop | `python-webapp-devops/.env` |
| Azure VM | `/opt/banking/.env` (mode 600, owner `azureuser`) |

## Variables

| Variable | Used by | Laptop | Server | Notes |
|---|---|---|---|---|
| `LOG_LEVEL` | Django, Gunicorn, Celery | `INFO` | `INFO` | `DEBUG` for more detail |
| `WEB_CONCURRENCY` | Gunicorn | `2` | `2` | Number of Uvicorn worker processes |
| `HTTP_PORT` | Compose (nginx) | `80` | `80` | Host port Nginx listens on |
| `REGISTRY` | Compose, deploy.sh | empty | `<acr>.azurecr.io` | Empty means images are built locally and named `banking/...` |
| `DJANGO_DEBUG` | Django | `false` | `false` | Never `true` on a public server |
| `DJANGO_SECRET_KEY` | Django | any string | long random string | Signs sessions and CSRF tokens |
| `DJANGO_ALLOWED_HOSTS` | Django | `localhost,127.0.0.1` | `localhost,127.0.0.1,<public ip>` | Comma separated. Keep `localhost` for health checks |
| `DJANGO_CSRF_TRUSTED_ORIGINS` | Django | `http://localhost` | `http://<public ip>` | Scheme + host of the site |
| `POSTGRES_DB` / `POSTGRES_USER` / `POSTGRES_PASSWORD` | postgres container | | | Creates the database on first start |
| `DB_HOST` / `DB_PORT` / `DB_NAME` / `DB_USER` / `DB_PASSWORD` | Django | `db` / `5432` / ... | same | Must match the `POSTGRES_*` values |
| `REDIS_URL` | Celery | `redis://redis:6379/0` | same | Broker and result backend |

Set by `deploy.sh` at deploy time, not in `.env`:

| Variable | Meaning |
|---|---|
| `IMAGE_TAG` | Release to run, for example `1.0.0-19916f2` |

## How settings are read

`banking_system/settings.py` reads each value with `os.environ`. If `DB_HOST`
is not set at all, Django falls back to a local SQLite file, which is what the
unit tests use on a laptop.

## Changing a value on the server

```bash
cd /opt/banking
nano .env
IMAGE_TAG=$(cat .current-release) docker compose up -d
```

Compose recreates only the containers whose configuration changed. Pass
`IMAGE_TAG` so it keeps running the current release instead of `latest`.

## Adding a second server

Create another VM (section 4.5), give its managed identity `AcrPull`, write its
own `/opt/banking/.env` with its own secrets and IP, and point a copy of the
deploy job at it. Nothing in the images changes.
