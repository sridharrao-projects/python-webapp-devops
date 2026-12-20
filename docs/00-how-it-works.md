# How It Works

## What we built

A banking website where customers can open an account, deposit money, withdraw
money and see their statement. It runs on one Azure virtual machine, and every
change pushed to GitHub goes live automatically.

## How we set it up

These are the steps we followed, in order. Each one has its own section.

1. **Took the application from open source.**
   The banking app is [saadmk11/banking-system](https://github.com/saadmk11/banking-system)
   (MIT licence). We kept its code and history, upgraded it to current
   Django and Celery, and made it read its settings from a `.env` file.
   Our commits sit on top of the original history:

   ![Commit history](images/06-07-commits.png)
2. **Packaged it.** Added `pyproject.toml` so `python -m build` makes a wheel
   file, and pinned exact versions in `requirements.txt`.
3. **Put it in containers.** One Docker image for the app, one for Nginx, and a
   `docker-compose.yml` that starts all six parts together.
4. **Tested it on a laptop.** Ran the tests, built the wheel, started the full
   stack with Docker and used the site in a browser.
5. **Installed the Azure CLI and signed in.** ([section 2](02-azure-cli-setup.md))
6. **Created the Azure resources** with commands: resource group, container
   registry, firewall (NSG), static IP and the VM. ([section 4](04-azure-infrastructure.md))
7. **Deployed by hand once** to prove the server works.
   ([section 5](05-manual-deployment.md))
8. **Set up GitHub Actions** so every push to `main` builds and deploys on its
   own. ([section 6](06-github-actions.md))

## The flow of a change

```
 Developer laptop                GitHub                        Azure
 ----------------                ------                        -----
 edit code
 run tests
 git push main  ───────────►  build-deploy workflow
                               1. test
                                  lint + tests on PostgreSQL
                               2. build
                                  wheel file  ──► kept in GitHub
                                  Docker images ─────────────► Container Registry
                               3. deploy                       (bankingportal7234)
                                  open SSH for this run ─────► Firewall (NSG)
                                  run deploy.sh on VM ───────► VM pulls new images
                                  check /health/                restarts containers
                                  close SSH again               rolls back if unhealthy
                               4. release
                                  new version? create
                                  GitHub release v1.x.x
```

## What runs on the server

```
 Browser ──► port 80 ──► Nginx ──► Django web app ──► PostgreSQL
                          │                     └──► Redis ◄── Celery worker
                          └─ static files                 ◄── Celery beat (schedule)
```

| Part | What it does |
|---|---|
| Nginx | Receives every request, serves CSS/JS, passes the rest to Django |
| Web (Django + Gunicorn + Uvicorn) | The banking website itself |
| PostgreSQL | Stores customers, accounts and transactions |
| Redis | Queue for background jobs |
| Celery worker | Runs background jobs, like adding interest |
| Celery beat | Starts the interest job on the 1st of every month |

## Where things are

![GitHub repository](images/06-06-repo.png)

| Thing | Location |
|---|---|
| Source code | https://github.com/sridharrao-projects/python-webapp-devops |
| Pipeline runs | GitHub > Actions > build-deploy |
| Wheel files | GitHub > Releases, and each run's Artifacts |
| Docker images | Azure Container Registry `bankingportal7234.azurecr.io` |
| Live site | http://20.204.0.134 |
| App files on the server | `/opt/banking` |
| Server settings and passwords | `/opt/banking/.env` on the VM |
