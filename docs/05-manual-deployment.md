# 5. Manual deployment

The first release is pushed and deployed by hand. This is the same sequence
the pipeline automates in section 6, so it is worth doing once manually.

Use the variables from section 4 (`$RG`, `$ACR`, `$VMIP`).

## 5.1 Build and tag the release images

The image tag is `<version>-<short commit>`, which ties every image to one
commit.

```powershell
$VERSION = (Select-String "__version__ = '(.+)'" banking_system\__init__.py).Matches.Groups[1].Value
$SHA = git rev-parse --short HEAD
$TAG = "$VERSION-$SHA"
$REGISTRY = "$ACR.azurecr.io"
$TAG

docker build --build-arg APP_VERSION=$TAG --build-arg GIT_SHA=$SHA -t "$REGISTRY/banking-web:$TAG" .
docker build --build-arg APP_VERSION=$TAG --build-arg GIT_SHA=$SHA -t "$REGISTRY/banking-nginx:$TAG" nginx
```

The version and commit are stored as image labels:

```powershell
docker inspect "$REGISTRY/banking-web:$TAG" --format "{{json .Config.Labels}}"
```

## 5.2 Push to Azure Container Registry

```powershell
az acr login --name $ACR
docker push "$REGISTRY/banking-web:$TAG"
docker push "$REGISTRY/banking-nginx:$TAG"

az acr repository list --name $ACR -o table
az acr repository show-tags --name $ACR --repository banking-web -o table
```

![Image tags in the registry](images/05-01-acr-tags.png)

## 5.3 Prepare the server configuration

The server needs two files in `/opt/banking`:

| File | Comes from |
|---|---|
| `docker-compose.yml` | the repository (copied on every deploy) |
| `deploy.sh` | the repository, `deploy/deploy.sh` (copied on every deploy) |
| `.env` | written once by hand, never in git |

Generate the secrets:

```powershell
python -c "import secrets; print(secrets.token_urlsafe(50))"   # DJANGO_SECRET_KEY
python -c "import secrets; print(secrets.token_urlsafe(24))"   # database password
```

Copy the deploy files and open a shell on the VM:

```powershell
scp -i $HOME\.ssh\banking_vm docker-compose.yml deploy/deploy.sh "azureuser@${VMIP}:/opt/banking/"
ssh -i $HOME\.ssh\banking_vm azureuser@$VMIP
```

On the VM, create `.env` from `.env.example` with the real values:

```bash
cd /opt/banking
nano .env
```

```ini
LOG_LEVEL=INFO
WEB_CONCURRENCY=2
HTTP_PORT=80

REGISTRY=<acr-name>.azurecr.io

DJANGO_DEBUG=false
DJANGO_SECRET_KEY=<generated secret key>
DJANGO_ALLOWED_HOSTS=localhost,127.0.0.1,<vm-public-ip>
DJANGO_CSRF_TRUSTED_ORIGINS=http://<vm-public-ip>

POSTGRES_DB=banking
POSTGRES_USER=banking
POSTGRES_PASSWORD=<generated db password>

DB_HOST=db
DB_PORT=5432
DB_NAME=banking
DB_USER=banking
DB_PASSWORD=<same db password>

REDIS_URL=redis://redis:6379/0
```

```bash
chmod 600 .env
chmod +x deploy.sh
```

`localhost` must stay in `DJANGO_ALLOWED_HOSTS`: the health checks call the app
as `localhost`.

## 5.4 Deploy

```bash
/opt/banking/deploy.sh <tag>
```

What `deploy.sh` does:

1. Loads `/opt/banking/.env`.
2. `az login --identity` with the VM's managed identity, then
   `az acr login` (no password stored on the server).
3. `docker compose pull` and `docker compose up -d` with `IMAGE_TAG=<tag>`.
4. Polls `http://localhost/health/` for up to 150 seconds.
5. On success writes the tag to `.current-release` and appends to
   `releases.log`.
6. On failure prints the web logs and, if a previous release exists, starts it
   again.

```
[2026-12-20 09:13:53] Logging in to bankingportal7234.azurecr.io
[2026-12-20 09:13:57] Pulling images for 1.0.0-19916f2
[2026-12-20 09:14:12] Starting containers
[2026-12-20 09:14:32] Waiting for /health/
[2026-12-20 09:14:32] Release 1.0.0-19916f2 is live
```

![deploy.sh output](images/05-02-deploy-log.png)

## 5.5 Verify

On the VM:

```bash
docker compose -f /opt/banking/docker-compose.yml ps
cat /opt/banking/releases.log
curl -s localhost/health/
```

![Server status](images/05-03-server-status.png)

From the laptop:

```powershell
curl "http://$VMIP/health/"
```

![Health check from the browser](images/05-04-health.png)

Open `http://<vm-public-ip>` in the browser and run through register, deposit,
withdraw and the transaction report.

![Home page on Azure](images/05-05-azure-home.png)

![Transaction report on Azure](images/05-06-azure-statement.png)

Create the staff account on the server:

```bash
cd /opt/banking
docker compose exec web django-admin createsuperuser
```

## 5.6 Roll back by hand

Every release tag stays in the registry, so going back is one command:

```bash
cat /opt/banking/releases.log
/opt/banking/deploy.sh <previous tag>
```
