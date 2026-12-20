# Online Banking Portal: Build, Deploy and Run

Live site: **http://20.204.0.134**

| # | Section | Read this to |
|---|---|---|
| 0 | [How it works](00-how-it-works.md) | Understand the whole setup and flow in 5 minutes |
| 1 | [Overview](01-overview.md) | See the parts, tools and versioning |
| 2 | [Azure CLI setup](02-azure-cli-setup.md) | Install the Azure CLI and sign in |
| 3 | [Local build and packaging](03-local-build.md) | Test, package and run the app on a laptop |
| 4 | [Azure infrastructure](04-azure-infrastructure.md) | Create the registry, network and VM |
| 5 | [Manual deployment](05-manual-deployment.md) | Deploy a release by hand |
| 6 | [GitHub Actions pipeline](06-github-actions.md) | Make every push to `main` deploy itself |
| 7 | [Configuration](07-configuration.md) | Know what each `.env` setting does |
| 8 | [Logs and troubleshooting](08-logs-troubleshooting.md) | Fix things when they break |
| 9 | [Clean up](09-cleanup.md) | Stop or delete the Azure resources |
| 10 | [Set up on a new laptop](10-new-laptop-setup.md) | Get a new team member working |
| 11 | [Access and operations](11-access-and-operations.md) | Use and run the live site |
| 12 | [Test the flow](12-test-the-flow.md) | Check the site, background jobs, pipeline and rollback |

## How to read the commands

- Commands are for **PowerShell on Windows**, unless the block says `bash`.
  `bash` blocks run on the Azure VM.
- Replace anything in angle brackets, like `<acr-name>`, with your own value.
- **Screenshot:** lines mark the places to take a screenshot for this document.
  Save it in [images/](images/) with the name given.

## Names used

| Resource | Name |
|---|---|
| Resource group | `rg-banking-portal` |
| Region | Central India (`centralindia`) |
| Container registry | `bankingportal7234` (`bankingportal7234.azurecr.io`) |
| Virtual network / subnet | `vnet-banking` / `snet-app` |
| Firewall (network security group) | `nsg-banking-vm` |
| Public IP | `pip-banking-vm`, static, `20.204.0.134` |
| Virtual machine | `vm-banking-01`, Ubuntu 24.04, `Standard_B2ls_v2` (2 vCPU, 4 GB) |
| VM user | `azureuser` |
| App folder on the VM | `/opt/banking` |
| Pipeline identity (Entra app) | `gh-python-webapp-devops` |
| GitHub repository | `sridharrao-projects/python-webapp-devops` |
| GitHub environment | `azure` |
