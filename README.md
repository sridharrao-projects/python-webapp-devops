# Online Banking Portal

A Django banking portal packaged, containerised and deployed to an Azure VM with
GitHub Actions.

The application is the open-source
[saadmk11/banking-system](https://github.com/saadmk11/banking-system) project
(MIT licence). Its full commit history is kept in this repository. On top of it
this repo adds the build, packaging and deployment tooling, plus a few small
changes needed to run it on current versions of Django and Celery.

## Features (from upstream)

- Customer registration with Savings / Current account types
- Deposit and withdraw with minimum and maximum limits
- Transaction report with a date range filter and running balance
- Interest calculated on a schedule by Celery beat
- Django admin for bank staff

## Stack

| Layer | Technology |
|---|---|
| Web app (UI rendered in Python) | Django 5.2 templates + Tailwind CSS |
| App server | Gunicorn with Uvicorn workers (ASGI) |
| Background jobs | Celery worker + Celery beat |
| Database | PostgreSQL 16 |
| Message broker | Redis 7 |
| Reverse proxy / static files | Nginx |
| Packaging | `pyproject.toml` + setuptools, built with `python -m build` |
| Images | Docker, stored in Azure Container Registry (ACR) |
| Hosting | Azure VM (Ubuntu 24.04), Docker Compose |
| CI/CD | GitHub Actions (OIDC to Azure, SSH deploy) |

## Repository layout

```
accounts/ core/ transactions/   Django apps (upstream)
banking_system/                 Django project: settings, urls, celery, version
docker/                         container entrypoint and gunicorn config
nginx/                          Nginx image and site config
deploy/deploy.sh                release script run on the server
deploy/vm-cloud-init.sh         first-boot script for the Azure VM
deploy/azure/                   federated credential for GitHub OIDC
.github/workflows/              build-deploy pipeline
docs/                           build and release runbook
Dockerfile                      application image (wheel install)
docker-compose.yml              full stack: nginx, web, worker, beat, db, redis
pyproject.toml                  package metadata (version comes from banking_system/__init__.py)
requirements.txt                pinned runtime dependencies
.env.example                    configuration template
```

## Run it locally

Needs Docker Desktop.

```
cp .env.example .env
docker compose up -d --build
```

Open http://localhost. Register a customer, deposit, withdraw, then open the
transaction report.

Create a staff login for `/admin/`:

```
docker compose exec web django-admin createsuperuser
```

## Documentation

The full runbook, from Azure CLI setup to the automated pipeline, is
in [docs/](docs/README.md).

## Licence

MIT. See [LICENSE](LICENSE). Original work copyright Maksudul Haque (saadmk11).
