# 11. Access and Operations

Login details (admin password, database password, keys) are not in this
repository. They are in the private handover document given to the project
owner.

## Where the app is

| What | URL |
|---|---|
| Website | http://20.204.0.134 |
| Health check | http://20.204.0.134/health/ |
| Admin panel (bank staff) | http://20.204.0.134/admin/ |

Only port 80 (HTTP) is open to the internet. SSH (22) is open only to the
owner's IP, and to GitHub Actions for a minute during each deployment.
There is no domain name or HTTPS yet (see "Next steps").

## What customers can do

| Page | URL | What happens |
|---|---|---|
| Register | `/accounts/register/` | Creates a login and a bank account. Account number is shown after sign-up. |
| Log in / out | `/accounts/login/`, `/accounts/logout/` | |
| Deposit | `/transactions/deposit/` | Minimum 10. First deposit starts the interest clock. |
| Withdraw | `/transactions/withdraw/` | Minimum 10, up to the account type's limit, never more than the balance. |
| Transaction report | `/transactions/report/` | All transactions with balance after each one. Filter by date range. |

Account types (created automatically):

| Type | Max withdrawal | Interest per year | Interest added |
|---|---|---|---|
| Savings | 50,000 | 4% | 4 times a year |
| Current | 200,000 | 0% | once a year |

![Login page](images/11-01-login.png)

![Deposit page](images/11-02-deposit.png)

Withdrawing more than the account type allows is refused:

![Withdraw limit](images/11-03-withdraw-limit.png)

![Live site on Azure](images/05-05-azure-home.png)

![Transaction report on Azure](images/05-06-azure-statement.png)

## What bank staff can do (admin panel)

At `/admin/` with a staff login:

- See and edit customers, bank accounts, addresses and transactions
- Add or change account types (limits and interest rates)
- See and change the interest schedule under **Periodic tasks**

![Admin home](images/11-04-admin-home.png)

![Bank accounts in admin](images/11-05-admin-accounts.png)

![Interest schedule in admin](images/11-06-admin-periodic-tasks.png)

Create another staff login on the server:

```bash
cd /opt/banking
IMAGE_TAG=$(cat .current-release) docker compose exec web django-admin createsuperuser
```

## Everyday operations

All commands run on the VM in `/opt/banking`. Set the tag first so Compose
refers to the running release:

```bash
cd /opt/banking
export IMAGE_TAG=$(cat .current-release)
```

| Task | Command |
|---|---|
| Is everything running? | `docker compose ps` |
| Which version is live? | `cat .current-release` or `curl -s localhost/health/` |
| Release history | `cat releases.log` |
| Follow logs | `docker compose logs -f --tail 100` |
| Logs of one part | `docker compose logs web` (or `nginx`, `worker`, `beat`, `db`) |
| Restart one part | `docker compose restart web` |
| Restart everything | `docker compose restart` |
| Deploy a specific version | `./deploy.sh <tag>` |
| Run the interest job now | `docker compose exec worker celery -A banking_system call calculate_interest` |
| Open a database shell | `docker compose exec db psql -U banking banking` |
| Disk space | `df -h` and `docker system df` |
| Clean old images | `docker image prune -a` |

## Backup and restore the database

Backup:

```bash
cd /opt/banking
docker compose exec -T db pg_dump -U banking banking | gzip > backup-$(date +%F).sql.gz
```

Copy it off the server:

```powershell
scp -i $HOME\.ssh\banking_vm azureuser@20.204.0.134:/opt/banking/backup-*.sql.gz .
```

Restore (stops the app while restoring):

```bash
docker compose stop web worker beat
gunzip -c backup-YYYY-MM-DD.sql.gz | docker compose exec -T db psql -U banking banking
docker compose start web worker beat
```

## Start and stop the server

From any laptop with the Azure CLI:

```powershell
az vm deallocate -g rg-banking-portal -n vm-banking-01    # stop, compute billing stops
az vm start      -g rg-banking-portal -n vm-banking-01    # start, site is back in 2-3 minutes
```

The IP stays the same. Containers start on their own.

## Cost (approximate, Central India)

| Resource | Monthly |
|---|---|
| VM Standard_B2ls_v2 (running all month) | about $30 |
| OS disk 30 GB Standard SSD | about $2.50 |
| Static public IP | about $3.60 |
| Container Registry Basic | about $5 |
| **Total** | **about $41** |

Deallocating the VM when not in use removes most of the VM cost.

## Next steps

- Point a domain name at `20.204.0.134` and add HTTPS (for example Certbot with
  Nginx), then set `DJANGO_CSRF_TRUSTED_ORIGINS` to the `https://` address.
- Schedule the database backup with cron and copy it to Azure Blob Storage.
