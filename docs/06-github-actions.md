# 6. GitHub Actions pipeline

After this section every push to `main` is tested, packaged, pushed to the
registry and deployed to the VM without anyone logging in to a server.

Workflow file: `.github/workflows/build-deploy.yml`

![Workflow file on GitHub](images/06-09-workflow-file.png)

## 6.1 How GitHub signs in to Azure

There is no Azure password or client secret in GitHub. Instead:

1. An **Entra ID app** (`gh-python-webapp-devops`) represents the pipeline.
2. A **federated credential** on that app says: trust tokens issued by GitHub
   for jobs of this repository running in the GitHub environment `azure`.
3. At run time `azure/login` asks GitHub for a short-lived OIDC token and
   exchanges it with Entra ID for an Azure access token.
4. The app only has the roles it needs, on the resources it needs:

| Role | Scope | Used for |
|---|---|---|
| AcrPush | the container registry | pushing images |
| Network Contributor | `nsg-banking-vm` only | opening and closing SSH for the runner |

## 6.2 Create the repository

```powershell
gh repo create <owner>/python-webapp-devops --public `
  --description "Django banking portal: packaging, Docker, Azure VM deployment and GitHub Actions CI/CD"
git remote add origin https://github.com/<owner>/python-webapp-devops.git
```

Do not push yet. The variables and the Azure identity must exist first, or the
first run fails at the Azure login step.

## 6.3 Entra ID app and federated credential

```powershell
$APP_ID = az ad app create --display-name gh-python-webapp-devops --query appId -o tsv
$SP_ID  = az ad sp create --id $APP_ID --query id -o tsv
```

GitHub puts numeric ids into the token subject, in the form
`repo:<owner>@<owner-id>/<repo>@<repo-id>:environment:<env>`. Look them up:

```powershell
gh api users/<owner> --jq .id
gh api repos/<owner>/python-webapp-devops --jq .id
```

Fill them into `deploy/azure/federated-credential.json` (save a copy, do not
commit your ids if you prefer) and create the credential:

```json
{
  "name": "github-actions-azure",
  "issuer": "https://token.actions.githubusercontent.com",
  "subject": "repo:<owner>@<owner-id>/python-webapp-devops@<repo-id>:environment:azure",
  "audiences": ["api://AzureADTokenExchange"]
}
```

```powershell
az ad app federated-credential create --id $APP_ID --parameters federated-credential.json
az ad app federated-credential list --id $APP_ID --query "[].subject" -o tsv
```

![Federated credential](images/06-01-federated.png)

**Screenshot:** `06-01-federated-credential.png`
(Entra ID > App registrations > gh-python-webapp-devops > Certificates & secrets > Federated credentials)

## 6.4 Role assignments for the pipeline

```powershell
$ACR_ID = az acr show -n $ACR --query id -o tsv
$NSG_ID = az network nsg show -g $RG -n nsg-banking-vm --query id -o tsv

az role assignment create --assignee-object-id $SP_ID --assignee-principal-type ServicePrincipal `
  --role AcrPush --scope $ACR_ID

az role assignment create --assignee-object-id $SP_ID --assignee-principal-type ServicePrincipal `
  --role "Network Contributor" --scope $NSG_ID
```

## 6.5 GitHub environment, variables and secret

The `azure` environment is limited to the `main` branch. Only jobs in that
environment can get an Azure token.

```powershell
$R = "<owner>/python-webapp-devops"
gh api -X PUT repos/$R/environments/azure `
  -F "deployment_branch_policy[protected_branches]=false" `
  -F "deployment_branch_policy[custom_branch_policies]=true"
gh api -X POST repos/$R/environments/azure/deployment-branch-policies -f name=main -f type=branch
```

Repository variables (not secret, visible in logs):

```powershell
gh variable set AZURE_CLIENT_ID       -R $R -b $APP_ID
gh variable set AZURE_TENANT_ID       -R $R -b (az account show --query tenantId -o tsv)
gh variable set AZURE_SUBSCRIPTION_ID -R $R -b (az account show --query id -o tsv)
gh variable set AZURE_RESOURCE_GROUP  -R $R -b $RG
gh variable set AZURE_NSG_NAME        -R $R -b nsg-banking-vm
gh variable set ACR_LOGIN_SERVER      -R $R -b "$ACR.azurecr.io"
gh variable set VM_HOST               -R $R -b $VMIP
gh variable set VM_USER               -R $R -b azureuser
```

Repository secret (the private SSH key):

```powershell
Get-Content $HOME\.ssh\banking_vm -Raw | gh secret set VM_SSH_PRIVATE_KEY -R $R
```

```powershell
gh variable list -R $R
gh secret list -R $R
```

![Repository variables and secret](images/06-02-gh-vars.png)

**Screenshot:** `06-02-repo-variables.png` (Settings > Secrets and variables > Actions)
and `06-03-environment.png` (Settings > Environments > azure)

## 6.6 What the workflow does

Triggers: every push to `main`, and **Run workflow** on the Actions tab.
Pushes that only change `docs/` or `.md` files do not start a run.
Runs never overlap (`concurrency: build-deploy`), so two pushes deploy one
after the other.

### Job 1: test

Runs on a fresh Ubuntu runner with a PostgreSQL 16 service container.

| Step | Command |
|---|---|
| Install | `pip install -r requirements.txt ruff` |
| Lint | `ruff check .` |
| Migrations committed | `python manage.py makemigrations --check --dry-run` |
| Django checks | `python manage.py check` |
| Tests on PostgreSQL | `python manage.py test --verbosity 2` |

### Job 2: build (environment `azure`)

| Step | Result |
|---|---|
| Work out version | `__version__` from the code, image tag `<version>-<short sha>` |
| `python -m build` | wheel + sdist, uploaded as the run artifact `banking-system-<tag>` |
| `docker build` | `banking-web` and `banking-nginx` with version and commit labels |
| Azure login (OIDC) | short-lived token for the Entra app |
| Push | `<acr>/banking-web:<tag>`, `:latest`, same for nginx |

### Job 3: deploy (environment `azure`)

| Step | Result |
|---|---|
| Allow SSH from this runner | NSG rule `gh-ssh-<run id>` for the runner's public IP only |
| Copy release files | `docker-compose.yml` and `deploy.sh` to `/opt/banking` |
| Deploy | `deploy.sh <tag>`: pull, start, health check, roll back on failure |
| Smoke test | `curl http://<vm>/health/` from the runner must report `"status": "ok"` |
| Remove SSH rule | always runs, even if the deploy failed |

### Job 4: release

Checks whether GitHub release `v<version>` exists. If not, creates it from this
commit with the wheel and sdist attached and generated release notes.
Pushing more commits with the same version deploys them but does not create
another release.

Every push shows up as a run in the Actions tab:

![Actions runs](images/06-08-actions-list.png)

## 6.7 First run

```powershell
git push -u origin main
gh run watch
```

A successful run takes about 4 minutes:

![Pipeline run with all four jobs green](images/06-04-run-summary.png)

The release created by the first run, with the wheel and sdist attached:

![GitHub release v1.0.0](images/06-05-release.png)

## 6.8 Day-to-day release flow

1. Make the change, run `python manage.py test` locally.
2. For a new release, bump `__version__` in `banking_system/__init__.py`
   (for example `1.0.0` to `1.1.0`).
3. Commit and push to `main`.
4. Watch the run. When it is green, `/health/` on the VM shows the new version.

```powershell
curl http://<vm-public-ip>/health/
```

```json
{"status": "ok", "version": "1.1.0", "database": "up"}
```

## 6.9 Re-run or roll back

- **Re-deploy the same commit:** Actions > build-deploy > Run workflow.
- **Roll back:** revert the commit on `main` and push, or run
  `deploy.sh <older tag>` on the VM (section 5.6).
