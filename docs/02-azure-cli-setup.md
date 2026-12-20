# 2. Azure CLI setup

Everything in Azure is created from the command line with the Azure CLI, signed
in as your own Azure account. GitHub Actions gets its own identity later
(section 6); you do not share your login with it.

## 2.1 Prerequisites on the laptop

| Tool | Check |
|---|---|
| Git | `git --version` |
| Python 3.12 or newer | `python --version` |
| Docker Desktop | `docker version` and `docker compose version` |
| GitHub CLI (optional) | `gh --version` |

## 2.2 Install the Azure CLI

```powershell
winget install --id Microsoft.AzureCLI -e
```

Accept the Windows administrator prompt. When the installer finishes, open a new
terminal. Terminals inside VS Code keep the old PATH until VS Code restarts, so
either restart VS Code or refresh the PATH in the current window:

```powershell
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
az version
```

![az version](images/02-01-az-version.png)

## 2.3 Sign in

```powershell
az login
```

A browser window opens. Sign in with the account that owns the subscription.
If you have more than one subscription, pick the one to use:

```powershell
az account list --output table
az account set --subscription "<subscription name or id>"
az account show --output table
```

![az account show](images/02-03-az-account.png)

**Screenshot:** `02-02-az-login.png` (the browser sign-in page)

## 2.4 Register the resource providers

A new subscription has most resource providers switched off. Register the three
this project uses (takes one or two minutes):

```powershell
az provider register --namespace Microsoft.Compute
az provider register --namespace Microsoft.Network
az provider register --namespace Microsoft.ContainerRegistry

az provider show -n Microsoft.Compute --query registrationState -o tsv
```

Wait until all three report `Registered`.

![Providers registered](images/02-04-providers.png)

## 2.5 Check VM quota

Free trial subscriptions allow 4 vCPUs per VM family per region. The VM used here
needs 2.

```powershell
az vm list-usage --location centralindia --output table
```

![VM quota](images/02-05-quota.png)

Also check which small sizes this subscription can actually use in the region.
Availability changes and some sizes are blocked for trial subscriptions:

```powershell
az vm list-skus --location centralindia --resource-type virtualMachines `
  --query "[?starts_with(name,'Standard_B2')].{name:name, restrictions:join(',', restrictions[].reasonCode)}" `
  --output table
```

A size with no restriction, or only a `Zone` restriction, can be used without
pinning a zone. In our case `Standard_B2s` was not offered and
`Standard_B2ls_v2` (2 vCPU, 4 GB) was used instead.

## 2.6 Create an SSH key for the VM

A dedicated key keeps this server separate from any keys you already have.

```powershell
ssh-keygen -t ed25519 -C "banking-vm" -f $HOME\.ssh\banking_vm
```

Press Enter for an empty passphrase (GitHub Actions will use this key).
You now have:

- `~/.ssh/banking_vm` (private key, keep it safe, it goes into a GitHub secret)
- `~/.ssh/banking_vm.pub` (public key, goes onto the VM)
