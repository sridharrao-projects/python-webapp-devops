# 12. Test the Flow

A checklist to prove everything works, from the website to the pipeline.
Tick each line.

## 12.1 The live site

| # | Step | Expected |
|---|---|---|
| 1 | Open http://20.204.0.134/health/ | `{"status": "ok", "version": "1.0.0", "database": "up"}` |
| 2 | Open http://20.204.0.134 | Home page with Login and Register buttons |
| 3 | Register a new customer, account type **Savings** | Redirected to Deposit, green message with the new account number |
| 4 | Deposit 5000 | "5000$ was deposited" and the report shows balance 5000 |
| 5 | Deposit 5 | Error: "You need to deposit at least 10 $" |
| 6 | Withdraw 1200 | Report shows a Withdrawal row and final balance 3800 |
| 7 | Withdraw 999999 | Error: "You can withdraw at most 50000.00 $" |
| 8 | Transaction report, pick a date range | Only rows in that range are shown |
| 9 | Log out, log in again with the same email | Lands on the site, balance unchanged |
| 10 | Open http://20.204.0.134/admin/ and log in as staff | Admin home with Accounts, Periodic Tasks, Transactions |
| 11 | Admin > User bank accounts | The new customer is listed with balance 3800 |
| 12 | Admin > Periodic tasks | `calculate_interest` is enabled, schedule `0 0 1 * *` (1st of each month) |

## 12.2 Background jobs

On the VM:

```bash
cd /opt/banking
export IMAGE_TAG=$(cat .current-release)
docker compose exec worker celery -A banking_system call calculate_interest
docker compose logs worker --tail 5
```

Expected: `Task calculate_interest[...] received` and `succeeded`.
Accounts whose interest month is now get an **Interest** row in their report.

## 12.3 The pipeline

Make a visible change and ship it.

1. On the laptop, change the version in `banking_system/__init__.py`:

```python
__version__ = '1.0.1'
```

2. Test and push:

```powershell
python manage.py test
git add banking_system/__init__.py
git commit -m "Release 1.0.1"
git push
```

3. Watch it:

```powershell
gh run watch
```

| # | Check | Expected |
|---|---|---|
| 1 | Actions tab | New run with test, build, deploy, release all green (about 4 minutes) |
| 2 | Run summary | Artifact `banking-system-1.0.1-<commit>` |
| 3 | `az acr repository show-tags -n bankingportal7234 --repository banking-web -o tsv` | New tag `1.0.1-<commit>` |
| 4 | http://20.204.0.134/health/ | `"version": "1.0.1"` |
| 5 | GitHub > Releases | `v1.0.1` with the wheel and sdist |
| 6 | Data | Customers and balances from before are still there |
| 7 | NSG rules | Only `allow-http` and `allow-ssh-admin`; the temporary `gh-ssh-*` rule is gone |

```powershell
az network nsg rule list -g rg-banking-portal --nsg-name nsg-banking-vm -o table
```

## 12.4 Rollback

Prove a bad release does not take the site down. On the VM:

```bash
cd /opt/banking
./deploy.sh does-not-exist
```

Expected: the pull fails, the script exits with an error, and the site keeps
running the previous release:

```bash
curl -s localhost/health/
cat .current-release
```

To go back to an older good release on purpose:

```bash
cat releases.log
./deploy.sh <older tag>
```

## 12.5 Restart survival

```powershell
az vm restart -g rg-banking-portal -n vm-banking-01
```

After 2 to 3 minutes http://20.204.0.134/health/ answers again and the data is
still there. Containers come back by themselves (`restart: unless-stopped`).
