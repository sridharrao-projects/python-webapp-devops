# 9. Clean up

## Pause to save cost

A deallocated VM stops compute billing. The disk, static IP and registry still
cost a little.

```powershell
az vm deallocate -g rg-banking-portal -n vm-banking-01
az vm start      -g rg-banking-portal -n vm-banking-01
```

The public IP is static, so nothing else needs updating after a start. The
containers come back on their own (`restart: unless-stopped`).

## Delete everything

Deleting the resource group removes the VM, disk, network, IP and registry.

```powershell
az group delete --name rg-banking-portal --yes --no-wait
```

Remove the pipeline identity:

```powershell
az ad app delete --id <app-id>
```

On GitHub, delete the `azure` environment and the variables and secret, or
archive the repository.

Locally:

```powershell
docker compose down -v
docker image prune -a
```
