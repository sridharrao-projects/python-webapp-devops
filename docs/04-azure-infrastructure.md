# 4. Azure infrastructure

Everything below is run from the laptop with the Azure CLI signed in
(section 2). Set the shared values once per terminal:

```powershell
$RG  = "rg-banking-portal"
$LOC = "centralindia"
$ACR = "bankingportal$(Get-Random -Minimum 1000 -Maximum 9999)"   # globally unique
$MYIP = (Invoke-RestMethod https://checkip.amazonaws.com).Trim()
$ACR; $MYIP
```

Write down the `$ACR` value. It is needed again in sections 5 and 6.

## 4.1 Resource group

A resource group holds everything for this project, so it can be deleted in one
go at the end.

```powershell
az group create --name $RG --location $LOC --tags project=python-webapp-devops
```

## 4.2 Container registry

Azure Container Registry stores the versioned Docker images. Basic tier is
enough. The admin user stays disabled: the VM and GitHub Actions get access
through Azure roles instead of a shared password.

```powershell
az acr create --resource-group $RG --name $ACR --sku Basic --admin-enabled false
az acr show --name $ACR --query loginServer -o tsv
```

```
bankingportal7234.azurecr.io
```

![Container registry](images/04-01-acr.png)

**Screenshot:** `04-01-acr-portal.png` (registry overview in the Azure portal)

## 4.3 Network security group

The firewall for the VM. HTTP is open to everyone; SSH only to your own IP.
GitHub Actions adds a temporary rule for itself during each deployment.

```powershell
az network nsg create -g $RG -n nsg-banking-vm -l $LOC

az network nsg rule create -g $RG --nsg-name nsg-banking-vm -n allow-http `
  --priority 1000 --direction Inbound --access Allow --protocol Tcp `
  --source-address-prefixes Internet --destination-port-ranges 80

az network nsg rule create -g $RG --nsg-name nsg-banking-vm -n allow-ssh-admin `
  --priority 1100 --direction Inbound --access Allow --protocol Tcp `
  --source-address-prefixes "$MYIP/32" --destination-port-ranges 22
```

![NSG rules](images/04-02-nsg.png)

## 4.4 Static public IP and virtual network

A static IP keeps the same address across VM restarts, so the GitHub variable
and the Django allowed hosts do not need to change.

```powershell
az network public-ip create -g $RG -n pip-banking-vm -l $LOC `
  --sku Standard --allocation-method Static

az network vnet create -g $RG -n vnet-banking -l $LOC `
  --address-prefixes 10.20.0.0/16 `
  --subnet-name snet-app --subnet-prefixes 10.20.1.0/24
```

## 4.5 Virtual machine

The VM is Ubuntu 24.04. On first boot cloud-init runs
`deploy/vm-cloud-init.sh`, which installs:

- Docker Engine and the Compose plugin (from Docker's apt repository)
- Azure CLI (used on the VM to log in to the registry)
- `/opt/banking`, owned by `azureuser`

`--assign-identity` gives the VM a managed identity, an Azure identity with no
password, used in the next step to pull images.

```powershell
az vm create -g $RG -n vm-banking-01 -l $LOC `
  --image Ubuntu2404 --size Standard_B2ls_v2 `
  --admin-username azureuser `
  --ssh-key-values "$HOME\.ssh\banking_vm.pub" `
  --vnet-name vnet-banking --subnet snet-app `
  --nsg nsg-banking-vm --public-ip-address pip-banking-vm `
  --os-disk-size-gb 30 --storage-sku StandardSSD_LRS `
  --assign-identity `
  --custom-data deploy/vm-cloud-init.sh `
  --tags project=python-webapp-devops
```

```
PublicIp      State       Identity
------------  ----------  ------------------------------------
20.204.0.134  VM running  5347f191-3914-4a72-9634-5eea50b0e21a
```

Save the public IP and the identity id:

```powershell
$VMIP = az vm show -d -g $RG -n vm-banking-01 --query publicIps -o tsv
$VM_PRINCIPAL = az vm show -g $RG -n vm-banking-01 --query identity.principalId -o tsv
```

![VM details](images/04-03-vm.png)

**Screenshot:** `04-02-vm-portal.png` (VM overview in the Azure portal)

## 4.6 Let the VM pull from the registry

```powershell
$ACR_ID = az acr show -n $ACR --query id -o tsv
az role assignment create --assignee-object-id $VM_PRINCIPAL `
  --assignee-principal-type ServicePrincipal `
  --role AcrPull --scope $ACR_ID
```

The registry now has two role assignments: `AcrPull` for the VM, and `AcrPush` for the pipeline (added in section 6).

![Registry role assignments](images/04-06-acr-roles.png)

## 4.7 Check the VM bootstrap

The cloud-init script takes 3 to 5 minutes. Check it over SSH:

```powershell
ssh -i $HOME\.ssh\banking_vm azureuser@$VMIP
```

```bash
cloud-init status          # status: done
cat /var/log/banking-bootstrap.done
docker --version
docker compose version
az version -o tsv --query '"azure-cli"'
ls -ld /opt/banking
exit
```

If SSH times out, the same checks can be run without SSH through Azure:

```powershell
az vm run-command invoke -g $RG -n vm-banking-01 --command-id RunShellScript `
  --scripts "cloud-init status; docker --version; ls -ld /opt/banking" `
  --query "value[0].message" -o tsv
```

```
[stdout]
status: done
Docker version 29.10.2, build 57d3ebd
drwxr-xr-x 2 azureuser azureuser 4096 Dec 20 09:00 /opt/banking
```

**Screenshot:** `04-03-vm-bootstrap.png`

## What exists now

```powershell
az resource list -g $RG --output table
```

![Resources in the group](images/04-05-resources.png)

**Screenshot:** `04-04-resource-group.png` (resource group in the Azure portal)
