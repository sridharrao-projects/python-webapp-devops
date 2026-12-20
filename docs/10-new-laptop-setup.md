# 10. Set Up on a New Laptop

Use this when someone new needs to work on the project. It takes about
30 minutes, most of it downloads.

## 10.1 Install the tools

| Tool | Download / command | Check |
|---|---|---|
| Git | https://git-scm.com/download/win | `git --version` |
| Python 3.12 or 3.13 | https://www.python.org/downloads/ | `python --version` |
| Docker Desktop | https://www.docker.com/products/docker-desktop/ | `docker compose version` |
| VS Code (optional) | https://code.visualstudio.com/ | |
| Azure CLI (only to manage Azure) | `winget install --id Microsoft.AzureCLI -e` | `az version` |
| GitHub CLI (optional) | `winget install --id GitHub.cli -e` | `gh --version` |

Start Docker Desktop once and wait until it says the engine is running.

## 10.2 Get the code

```powershell
cd $HOME\Desktop
git clone https://github.com/sridharrao-projects/python-webapp-devops.git
cd python-webapp-devops
```

## 10.3 Run the app with Docker (quickest)

```powershell
copy .env.example .env
docker compose up -d --build
```

Wait about a minute, then:

```powershell
docker compose ps
curl http://localhost/health/
```

Open http://localhost. To log in to `/admin/`:

```powershell
docker compose exec web django-admin createsuperuser
```

Stop it:

```powershell
docker compose down
```

## 10.4 Run the tests without Docker

```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt ruff build
ruff check .
python manage.py test
python -m build
```

If PowerShell blocks `Activate.ps1`, run this once:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
```

## 10.5 Get access to push code

1. The repository owner adds the person as a collaborator
   (GitHub > Settings > Collaborators).
2. They sign in on the laptop:

```powershell
gh auth login
```

3. Make a change, test, then:

```powershell
git add .
git commit -m "Describe the change"
git push
```

The push starts the pipeline. Watch it in the Actions tab. When it is green the
change is live.

## 10.6 Get access to the server (only if needed)

Day-to-day work does not need server access; the pipeline deploys.
For troubleshooting:

1. Get a copy of the private key `banking_vm` from the project owner and save it
   as `%USERPROFILE%\.ssh\banking_vm`.
2. Ask the owner to allow your IP on the firewall:

```powershell
az network nsg rule update -g rg-banking-portal --nsg-name nsg-banking-vm `
  -n allow-ssh-admin --source-address-prefixes <your-ip>/32
```

3. Connect:

```powershell
ssh -i $HOME\.ssh\banking_vm azureuser@20.204.0.134
```

## 10.7 Get access to Azure (only if needed)

The subscription owner adds the person in the Azure portal:
Resource group `rg-banking-portal` > Access control (IAM) > Add role assignment >
**Contributor** (or **Reader** to only look). Then on the laptop:

```powershell
az login
az account show --output table
```
