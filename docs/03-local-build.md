# 3. Local build and packaging

Before anything goes to Azure, the code is tested, packaged and run on the
laptop exactly the way the server will run it.

## 3.1 Get the code

```powershell
git clone https://github.com/<owner>/python-webapp-devops.git
cd python-webapp-devops
```

## 3.2 Virtual environment and dependencies

A virtual environment keeps the project's packages away from the system Python.

```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt
pip install build ruff
```

On Linux the activate step is `source .venv/bin/activate`.

### requirements.txt vs pyproject.toml

Both list dependencies, but for different readers.

| File | Purpose | Example |
|---|---|---|
| `pyproject.toml` | Package metadata. Says which versions the package **can** work with. Used by `pip install banking-system` and by `python -m build`. | `Django>=5.2,<5.3` |
| `requirements.txt` | Exact versions we test, build and ship. Used for the venv, CI and the Docker image. | `Django==5.2.20` |

`pyproject.toml` also holds the build settings:

```toml
[build-system]
requires = ["setuptools>=75", "wheel"]
build-backend = "setuptools.build_meta"

[project]
name = "banking-system"
dynamic = ["version"]          # read from banking_system/__init__.py

[tool.setuptools.package-data]
core = ["templates/**/*.html"] # templates ship inside the wheel
```

Check that the installed set is consistent:

```powershell
pip check
pip list
```

## 3.3 Lint and test

```powershell
ruff check .
python manage.py makemigrations --check --dry-run
python manage.py test
```

Expected:

```
Found 8 test(s).
System check identified no issues (0 silenced).
........
----------------------------------------------------------------------
Ran 8 tests in 2.255s

OK
```

Locally the tests use SQLite. In CI the same tests run against PostgreSQL.

![Tests passing](images/03-01-tests.png)

## 3.4 Build the Python package

```powershell
python -m build
dir dist
```

```
Successfully built banking_system-1.0.0.tar.gz and banking_system-1.0.0-py3-none-any.whl
```

| File | What it is |
|---|---|
| `banking_system-1.0.0.tar.gz` | Source distribution (sdist) |
| `banking_system-1.0.0-py3-none-any.whl` | Wheel, what gets installed into the image |

Check the wheel contains the templates and migrations:

```powershell
python -m zipfile -l dist\banking_system-1.0.0-py3-none-any.whl
```

![python -m build](images/03-02-build.png)

## 3.5 Configuration file

The app reads all settings from environment variables. Docker Compose loads them
from `.env`:

```powershell
copy .env.example .env
```

For a laptop the defaults work. Change `DJANGO_SECRET_KEY`, `POSTGRES_PASSWORD`
and `DB_PASSWORD` to anything you like (the two passwords must match).
See [section 7](07-configuration.md) for every variable.

## 3.6 Build the images and run the full stack

```powershell
docker compose up -d --build
docker compose ps
```

```
SERVICE   IMAGE                          STATUS
beat      banking/banking-web:latest     Up
db        postgres:16-alpine             Up (healthy)
nginx     banking/banking-nginx:latest   Up (healthy)
redis     redis:7-alpine                 Up (healthy)
web       banking/banking-web:latest     Up (healthy)
worker    banking/banking-web:latest     Up
```

How the application image is built (`Dockerfile`):

1. **Build stage**: installs `build` and runs `python -m build --wheel`.
2. **Runtime stage**: installs the pinned `requirements.txt`, then installs the
   wheel from stage 1 with `--no-deps`. Source code is not copied into the
   runtime image, only the built package.
3. Runs as a non-root user `app`.

![docker compose ps](images/03-03-compose-ps.png)

## 3.7 Check it works

```powershell
curl http://localhost/health/
```

```json
{"status": "ok", "version": "1.0.0", "database": "up"}
```

![Health check](images/03-04-health.png)

Open http://localhost in a browser, register a customer, deposit 5000,
withdraw 1200 and open the transaction report.

![Home page](images/03-local-home.png)

![Registration](images/03-local-register.png)

![Transaction report after a deposit and a withdrawal](images/03-local-statement.png)

Create an admin login for bank staff (`/admin/`):

```powershell
docker compose exec web django-admin createsuperuser
```

Check the background workers:

```powershell
docker compose logs worker --tail 5
docker compose logs beat --tail 5
```

```
worker-1  | Connected to redis://redis:6379/0
worker-1  | celery@fd1bec773932 ready.
beat-1    | beat: Starting...
beat-1    | DatabaseScheduler: Schedule changed.
```

![Celery worker log](images/03-05-worker-log.png)

Run the interest task once by hand to see it work:

```powershell
docker compose exec worker celery -A banking_system call calculate_interest
docker compose logs worker --tail 3
```

## 3.8 Stop

```powershell
docker compose down        # keeps the database volume
docker compose down -v     # also deletes the data
```
