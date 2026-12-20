# 1. Overview

## The application

The portal is the open-source Django project
[saadmk11/banking-system](https://github.com/saadmk11/banking-system) (MIT).
Customers register, pick a Savings or Current account, deposit and withdraw
money and download a statement. Interest is added on a schedule by Celery.

The UI is rendered by Django templates, so the frontend and backend are the
same Python application. The only changes made to the application were the ones
needed to run it on current Django/Celery and to configure it through
environment variables. Everything else in this repository is build and
deployment tooling.

## Runtime architecture

```
                    Internet
                        |
                  port 80 (NSG)
                        |
   +--------------------v---------------------  Azure VM (Ubuntu 24.04)
   |  nginx  ----- /static/ ---> static volume
   |    |
   |    +--------> web  (Gunicorn + Uvicorn workers, Django ASGI)  :8000
   |                 |            |
   |                 v            v
   |             postgres       redis  <---- worker (Celery)
   |               :5432        :6379  <---- beat   (Celery scheduler)
   +--------------------------------------------
```

All six services run as containers from one `docker-compose.yml`.
`web`, `worker` and `beat` use the same image and only differ in the command
(`web`, `worker`, `beat`) passed to `docker/entrypoint.sh`.

| Container | Image | Job |
|---|---|---|
| nginx | `<acr>/banking-nginx` | Reverse proxy, serves static files |
| web | `<acr>/banking-web` | Runs migrations, collects static files, starts Gunicorn |
| worker | `<acr>/banking-web` | Runs Celery tasks |
| beat | `<acr>/banking-web` | Schedules the monthly interest task |
| db | `postgres:16-alpine` | Database, data in the `pgdata` volume |
| redis | `redis:7-alpine` | Celery broker |

## How a change reaches the server

```
git push main
   |
   v
GitHub Actions: build-deploy
   1. test     lint, migration check, Django tests against PostgreSQL
   2. build    python -m build  -> wheel + sdist (kept as a build artifact)
               docker build     -> banking-web, banking-nginx
               push to Azure Container Registry as <version>-<commit> and latest
   3. deploy   open SSH on the NSG for the runner IP only
               copy docker-compose.yml + deploy.sh to /opt/banking
               deploy.sh: pull, start, health check, roll back on failure
               close SSH again
   4. release  first time a version reaches main: GitHub release v<version>
               with the wheel and sdist attached
```

## Tools

| Purpose | Tool |
|---|---|
| Language / framework | Python 3.13, Django 5.2 |
| Virtual env and dependencies | `venv`, `pip`, `requirements.txt` |
| Packaging | `pyproject.toml`, setuptools, `build` |
| App server | Gunicorn with `uvicorn-worker` (ASGI) |
| Web server | Nginx 1.27 |
| Containers | Docker, Docker Compose |
| Registry | Azure Container Registry (Basic) |
| Server | Azure Virtual Machine |
| CI/CD | GitHub Actions |
| Cloud auth from CI | Entra ID app + federated credential (OIDC, no stored secret) |

## Versioning

The version lives in one place: `banking_system/__init__.py`

```python
__version__ = '1.0.0'
```

- `pyproject.toml` reads it (`dynamic = ["version"]`), so the wheel is
  `banking_system-1.0.0-py3-none-any.whl`.
- Images are tagged `1.0.0-<short commit>` and `latest`.
- `/health/` reports it, so you can check what is running.
- The pipeline publishes GitHub release `v1.0.0` the first time that version is
  deployed. To cut the next release, change `__version__` and push to `main`.
