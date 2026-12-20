# 8. Logs and troubleshooting

## Where the logs are

| What | Command | Where |
|---|---|---|
| All containers | `docker compose logs -f --tail 100` | `/opt/banking` on the VM, or repo folder locally |
| Django + Gunicorn (requests, errors) | `docker compose logs web` | |
| Nginx access and error log | `docker compose logs nginx` | |
| Celery tasks | `docker compose logs worker` | |
| Scheduler | `docker compose logs beat` | |
| Database | `docker compose logs db` | |
| Releases deployed | `cat /opt/banking/releases.log` | VM |
| Release now running | `cat /opt/banking/.current-release` | VM |
| VM first boot | `sudo less /var/log/cloud-init-output.log` | VM |
| Pipeline | Actions tab, or `gh run view <id> --log-failed` | GitHub |

Container logs are rotated by Docker (`max-size 10m`, `max-file 5` per
container), so the disk does not fill up.

Useful filters:

```bash
docker compose logs web --since 30m | grep -E " 5[0-9]{2} |ERROR"
docker compose logs nginx | awk '{print $9}' | sort | uniq -c     # status code counts
docker compose ps                                                  # health of each container
docker stats --no-stream                                           # CPU and memory per container
```

## Health endpoint

`GET /health/` checks the database and returns the running version:

```json
{"status": "ok", "version": "1.0.0", "database": "up"}
```

`503` with `"database": "down"` means Django is up but cannot reach PostgreSQL.

## Problems met while building this, and the fixes

### Build and run

**Worker failed to boot: duplicate key ... pg_type**

```
psycopg.errors.UniqueViolation: duplicate key value violates unique constraint "pg_type_typname_nsp_index"
[ERROR] Worker (pid:8) exited with code 3
[ERROR] Reason: Worker failed to boot.
```

Two Gunicorn workers created the same tables at the same moment during
startup. Fix: schema changes run once, before Gunicorn starts. The container
entrypoint runs `django-admin migrate` and only then starts Gunicorn.

**`docker compose up` fails with "No such image: postgres:16-alpine"**

Compose occasionally skips the pull when other images are being built in the
same command. Pull first:

```powershell
docker compose pull db redis
docker compose up -d --build
```

**`failed to connect to the docker API at npipe:////./pipe/dockerDesktopLinuxEngine`**

Docker Desktop is not running. Start it and wait for the engine to show
"running".

**Celery: `ModuleNotFoundError: No module named 'celery.decorators'`**

Upstream code used the Celery 4 decorator. Celery 5 removed it; the task now
uses `from celery import shared_task`.

**`DisallowedHost at /` / `400 Bad Request`**

The host name or IP used in the browser is not in `DJANGO_ALLOWED_HOSTS`.
Add it to `.env` and run `docker compose up -d`.

**`403 CSRF verification failed` on a form**

The site origin is not in `DJANGO_CSRF_TRUSTED_ORIGINS`. It must include the
scheme, for example `http://20.204.0.134`.

### Azure

**`'az' is not recognized` right after installing**

The terminal was opened before the installer updated PATH. Restart VS Code or
reload PATH (section 2.2).

**`SkuNotAvailable ... Standard_B2s is currently not available in location 'CentralIndia'`**

Azure had no capacity for that size for this subscription. List what is
available (section 2.5) and pick another 2 vCPU size, for example
`Standard_B2ls_v2`.

**`An RSA key file or key value must be supplied to SSH Key Value`**

The key path could not be read. Usually a Git Bash path like
`/c/Users/...` passed to the Windows `az`. Use a Windows path
(`C:/Users/<you>/.ssh/banking_vm.pub`) or run the command from PowerShell.

**SSH to the VM times out from the laptop**

Check in this order:

1. VM is running: `az vm get-instance-view -g rg-banking-portal -n vm-banking-01 --query "instanceView.statuses[1].displayStatus"`
2. The NSG rule `allow-ssh-admin` has your current public IP:
   `az network nsg rule show -g rg-banking-portal --nsg-name nsg-banking-vm -n allow-ssh-admin --query sourceAddressPrefix`
3. Some mobile and home ISPs send traffic to different destinations from
   different public IPs, so the address that IP-check websites show is not the
   one Azure sees. Try from another network, or use Run Command, which needs
   no SSH:

```powershell
az vm run-command invoke -g rg-banking-portal -n vm-banking-01 `
  --command-id RunShellScript --scripts "docker compose -f /opt/banking/docker-compose.yml ps" `
  --query "value[0].message" -o tsv
```

**`deploy.sh`: `unauthorized: authentication required` on pull**

The VM identity cannot read the registry. Check the role:

```powershell
az role assignment list --scope (az acr show -n <acr> --query id -o tsv) -o table
```

`AcrPull` for the VM's principal id must be in the list.

### GitHub Actions

**`AADSTS700213: No matching federated identity record found for presented assertion subject`**

```
No matching federated identity record found for presented assertion subject
'repo:sridharrao-projects@371336751/python-webapp-devops@1504166743:environment:azure'
```

The subject in the federated credential must match the token exactly.
GitHub includes the owner and repository ids. Copy the subject from the error
and update the credential:

```powershell
az ad app federated-credential update --id <app-id> --federated-credential-id github-actions-azure `
  --parameters '{\"subject\":\"repo:<owner>@<owner-id>/<repo>@<repo-id>:environment:azure\"}'
```

**`AuthorizationFailed` on `az network nsg rule create`**

The pipeline app is missing Network Contributor on the NSG (section 6.4).

**`denied: requested access to the resource is denied` on `docker push`**

The pipeline app is missing AcrPush on the registry (section 6.4).

**Deploy step: `Permission denied (publickey)`**

`VM_SSH_PRIVATE_KEY` is not the private half of the key installed on the VM,
or it lost its line breaks. Set it again from the file:

```powershell
Get-Content $HOME\.ssh\banking_vm -Raw | gh secret set VM_SSH_PRIVATE_KEY -R <owner>/<repo>
```

**Deploy step: `Release ... failed health check`, then `Rolling back to ...`**

`deploy.sh` printed the last 50 lines of the web log just above. Typical causes
are a migration error or a wrong value in `/opt/banking/.env`. The previous
release is running again, so the site stays up while you fix it.

**Job waits on "Waiting for a runner" or is skipped**

Check Settings > Environments > azure. The deployment branch rule must allow
`main`.
