# interview-project

A minimal REST API (a single read-only endpoint) built with **Django 5 + Django REST Framework**, packaged with Docker, with its infrastructure described as code (Terraform/AWS) and CI/CD on GitHub Actions. Technical-test deliverable.

> **Honesty note about the deployment.** The infrastructure is **defined and validated** locally (`terraform fmt` / `init -backend=false` / `validate` / `tflint`), but **`terraform apply` is never run** and there is no AWS account connected. The **CI** pipeline runs fully green without AWS; the **CD** pipeline is written and correct, but it **does not run** without an account and secrets (this is expected for this deliverable). Nowhere in this repository is there applied infrastructure or a service deployed to a real account.

## Requirements coverage

| Requirement | Where it is satisfied in the repo |
| --- | --- |
| `GET /api/v1/person/{id}` returning `first_name` and `last_name` | Route `person/<int:id>/` in `people/urls.py`, mounted under `api/v1/` (`config/urls.py` → `config/api_urls.py`). View `PersonRetrieveView` (`RetrieveAPIView`) in `people/views.py` + `PersonSerializer` in `people/serializers.py`, which exposes **only** `first_name` and `last_name`. |
| Migrations handling | Initial migration `people/migrations/0001_initial.py`, applied with `python manage.py migrate`. |
| Table with **exactly 3 columns** (`id`, `first_name`, `last_name`) and an index on `id` | `Person` model in `people/models.py`: two `CharField`s (`first_name`, `last_name`) plus `id`. **The index on `id` is not hand-declared:** `id` is the primary key (`BigAutoField`), and PostgreSQL automatically creates a unique index for the PK. No redundant indexes are added; the table has exactly those three columns. |
| Terraform configuration | `terraform/` directory, split by domain: network (`network.tf`), security groups (`security_groups.tf`), RDS (`rds.tf`), ECR (`ecr.tf`), ALB (`alb.tf`), ECS (`ecs.tf`), IAM/OIDC (`iam.tf`), secrets (`secrets.tf`), logs (`logs.tf`) and `outputs.tf`. |
| GitHub Actions to deploy | `.github/workflows/`: `tests.yml` (reusable), `ci.yml` (checks) and `deploy.yml` (deployment). |
| Unit tests | `people/tests/test_serializers.py` and `people/tests/test_models.py` (marker `unit`, **no** database). |
| Integration tests | `people/tests/test_api.py` (marker `integration`, full HTTP stack with `APIClient` + database). |

## Architecture

The application is a single Django service served by gunicorn. At runtime, a request enters through a public Application Load Balancer and reaches the Fargate tasks in private subnets, which in turn talk to an RDS PostgreSQL instance that is also private. Access is controlled by three security groups **chained by reference** (not by IP ranges): the ALB's SG accepts traffic from the internet, the ECS SG accepts traffic only from the ALB's SG, and the RDS SG accepts traffic only from the ECS SG. RDS is not reachable from the internet (`publicly_accessible = false`).

### Request flow

```mermaid
flowchart LR
    Internet["Internet"] -->|"HTTP/HTTPS"| ALB["ALB<br/>(public subnet)"]
    ALB -->|"SG: from ALB only → :8000"| ECS["ECS Fargate / gunicorn<br/>(private subnet)"]
    ECS -->|"SG: from ECS only → :5432"| RDS["RDS PostgreSQL<br/>(private subnet, not public)"]
```

Security-group chain: `Internet → ALB-SG → ECS-SG → RDS-SG`, each link referencing the previous one via `referenced_security_group_id`.

### CI/CD

```mermaid
flowchart TD
    subgraph CI["CI — push and pull_request (no AWS)"]
        T["tests: docker compose run web pytest"]
        TF["terraform: fmt / validate / tflint"]
    end
    subgraph CD["CD — push to main only (requires AWS)"]
        OIDC["OIDC auth (short-lived token)"] --> BUILD["build + push to ECR"]
        BUILD --> REG["register task definition"]
        REG --> MIG["migration: one-off ECS task<br/>(gated on exit code)"]
        MIG -->|"exit 0"| UPD["update service + wait stable"]
    end
```

## Stack

- **Python 3.12** (base image `python:3.12-slim`)
- **Django 5** (`Django>=5.0,<6.0`) + **Django REST Framework** (`>=3.15,<4.0`)
- **PostgreSQL 16** (local via `postgres:16`; RDS engine `16`)
- **psycopg 3** (`psycopg[binary]`) and **django-environ** for environment-driven config
- **gunicorn** (`>=22.0,<23.0`) in the production image
- **Docker** (multi-stage build) + **docker compose** for the local environment
- **Terraform** `>= 1.6` with the AWS provider `~> 5.0` (and `random ~> 3.5`)
- **GitHub Actions** for CI/CD
- Test/lint tooling: **pytest**, **pytest-django**, **pytest-cov**, **factory_boy**, **ruff**

## Repository structure

```
.
├── config/                 # Django project: settings, URLs (api/v1/), health, WSGI/ASGI
│   ├── settings.py         # Single env-driven settings module
│   ├── urls.py             # Root URLconf; mounts everything under api/v1/
│   ├── api_urls.py         # Routes under api/v1/: health + people
│   └── views.py            # health endpoint (ALB liveness probe)
├── people/                 # Domain app
│   ├── models.py           # Person model (id, first_name, last_name)
│   ├── serializers.py      # PersonSerializer (first_name, last_name only)
│   ├── views.py            # PersonRetrieveView (RetrieveAPIView)
│   ├── urls.py             # Route person/<int:id>/
│   ├── migrations/         # 0001_initial.py
│   └── tests/              # Unit + integration tests + factories
├── terraform/              # Infrastructure as code (AWS)
│   ├── network.tf          # VPC, public/private subnets, NAT, routes
│   ├── security_groups.tf  # SGs chained ALB → ECS → RDS
│   ├── rds.tf  ecr.tf  alb.tf  ecs.tf  iam.tf  secrets.tf  logs.tf
│   ├── variables.tf  outputs.tf  providers.tf  versions.tf  backend.tf
│   └── .tflint.hcl
├── .github/
│   ├── workflows/          # tests.yml (reusable), ci.yml, deploy.yml
│   └── DEPLOY.md           # Secrets/variables deploy.yml needs
├── Dockerfile              # Multi-stage: base → dev → prod (prod = default target)
├── docker-compose.yml      # Local stack: web (Django) + db (postgres:16)
├── gunicorn.conf.py        # gunicorn config for the production image
├── pytest.ini              # Markers (unit/integration) and coverage over people
├── conftest.py             # Shared fixtures (api_client, person)
├── requirements.txt        # Runtime dependencies
└── requirements-dev.txt    # Test/lint dependencies
```

## Local development

**Prerequisite:** Docker (with `docker compose`). No Python or PostgreSQL needed on the host.

1. Create your environment file from the template:

   ```bash
   cp .env.example .env
   ```

2. Bring up the stack (`web` + `db` services):

   ```bash
   docker compose up
   ```

   The `web` service waits until Postgres is healthy and starts Django's development server on port **8000**. The `db` service (`postgres:16`) exposes its port to the host on **5437** (mapped to `5432` inside the compose network; the app connects internally to `db:5432` via `DATABASE_URL`).

3. Apply the migrations:

   ```bash
   docker compose run --rm web python manage.py migrate
   ```

4. Create a sample `Person` (note the `id` it prints):

   ```bash
   docker compose run --rm web python manage.py shell -c \
     "from people.models import Person; print(Person.objects.create(first_name='Ada', last_name='Lovelace').id)"
   ```

5. Hit the endpoints (replace `<id>` with the value above):

   ```bash
   # Health-check → 200 {"status": "ok"}
   curl -i http://localhost:8000/api/v1/health/

   # Existing person → 200 {"first_name": "Ada", "last_name": "Lovelace"}
   curl -i http://localhost:8000/api/v1/person/<id>/

   # Missing person → 404
   curl -i http://localhost:8000/api/v1/person/999999/
   ```

   To tear down: `docker compose down` (add `-v` to also drop the database volume).

## Tests

Tests run in the same `dev` image used for local development (container parity):

```bash
# Full suite (with a coverage report over the people app)
docker compose run --rm web pytest

# Unit only — does not touch the database
docker compose run --rm web pytest -m unit

# Integration only — full HTTP stack against the database
docker compose run --rm web pytest -m integration
```

- The `unit` and `integration` markers are declared in `pytest.ini` and enforced with `--strict-markers` (an unregistered marker fails).
- `pytest.ini` enables coverage over the `people` app (`--cov=people --cov-report=term-missing`), so each run prints the coverage report with the uncovered lines.
- Unit tests build in-memory instances (no `@pytest.mark.django_db`), so they run without a database; integration tests use `APIClient` and the real database.

## Infrastructure (Terraform)

The `terraform/` module (flat, at the root of the directory) defines:

- **Network** (`network.tf`): a VPC with **public** and **private** subnets across **2 AZs**, an Internet Gateway, a NAT gateway, and the corresponding route tables.
- **Security groups** (`security_groups.tf`): the `ALB → ECS → RDS` chain by SG reference.
- **RDS** (`rds.tf`): a **private** PostgreSQL instance (`publicly_accessible = false`), with encrypted storage, in a subnet group of the private subnets.
- **ECR** (`ecr.tf`): an image repository (immutable tags, scan on push, lifecycle policy).
- **ALB** (`alb.tf`): a public load balancer, an `ip` target group (required by Fargate), and an HTTP listener with a health check to `/api/v1/health/`.
- **ECS** (`ecs.tf`): cluster, Fargate task definition, and service in the private subnets.
- **IAM + OIDC** (`iam.tf`): execution and task roles, the GitHub OIDC provider, and a deploy role with a least-privilege policy.
- **Secrets** (`secrets.tf`) and **logs** (`logs.tf`): `DATABASE_URL` and `SECRET_KEY` in Secrets Manager; a CloudWatch log group.

### Local verification (no AWS)

All validation works offline, with no account or credentials:

```bash
cd terraform
terraform fmt -check -recursive
terraform init -backend=false      # no remote-state access
terraform validate
tflint --init && tflint
```

> These are exactly the commands the `terraform` job in `ci.yml` runs. **`terraform apply` is not run** in this deliverable: the infrastructure is defined and validated, not applied.

## CI/CD

Three workflows in `.github/workflows/`:

| Workflow | Trigger | Needs AWS? |
| --- | --- | --- |
| `tests.yml` | reusable (`workflow_call`) | No |
| `ci.yml` | every `pull_request` and every `push` | **No** |
| `deploy.yml` | `push` to `main` only | **Yes** |

- **`ci.yml`** runs green with no configuration at all: it calls the reusable test workflow (`docker compose run --rm web pytest`) and, in parallel, the static Terraform checks (`fmt` / `init -backend=false` / `validate` / `tflint`). None of this touches AWS.
- **`deploy.yml`** authenticates **exclusively via OIDC** (`id-token: write`, assuming `AWS_DEPLOY_ROLE_ARN`); there are **no long-lived access keys** stored. The flow: build + push the production image to ECR (tag = `github.sha`) → register a new task-definition revision → **migration as a one-off ECS task, gated on its exit code** (a non-zero code aborts the deploy **before** touching the service) → `update-service` + wait for it to stabilize.

The secrets and variables `deploy.yml` needs (all coming from `terraform output`) are documented in [`.github/DEPLOY.md`](.github/DEPLOY.md).

## Design decisions

- **Security groups chained by reference.** Rules use `referenced_security_group_id` (SG-to-SG), not IP ranges; RDS is private and only accepts traffic from the ECS SG. The exposure surface lives in the network layer, not in brittle IP lists.
- **Two separate IAM roles.** An *execution role* (the ECS agent: image pulls, logs, secret injection) and a *task role* (the app's runtime identity). The task role is declared **explicitly empty** because the app makes no AWS API calls: least privilege made explicit rather than omitted.
- **OIDC instead of access keys.** The pipeline assumes a role with a short-lived token; no long-lived credentials are stored in GitHub. The deploy role carries a least-privilege policy with resource-level scoping wherever the API allows it.
- **Migration as a separate, gated ECS task.** Migrations are not run on container startup (the prod `CMD` is gunicorn only). Running the migration as a one-off task avoids the race of multiple tasks migrating at once and lets the deploy **abort if the migration fails**, before updating the service.
- **`lifecycle.ignore_changes` on `task_definition`.** The pipeline owns the deployed revision (it points to the real image with a git-SHA tag). Without this, the next `terraform apply` would revert the service to the placeholder *bootstrap* image.
- **`DJANGO_ALLOWED_HOSTS = "*"` on the task.** Ingress security lives in the network layer (SG + private subnets), not in the `Host` header. Also, the ALB health check reaches the task by its ENI IP, which is why a wildcard host is needed.
- **`runtime_platform` pinned (`LINUX` / `X86_64`).** Determinism: the x86 CI runner produces amd64 images that match what Fargate expects, avoiding an *exec format error* if the image were ever built on arm64 (e.g. Apple Silicon).

### Deliberate simplifications for the exercise

Stated honestly; each has its production counterpart commented in the code:

- **A single NAT gateway** (`network.tf`): a SPOF (if its AZ goes down, the private subnets in the other AZ lose outbound internet). One is used to save cost; real HA would be one NAT per AZ.
- **Test-oriented RDS flags** (`rds.tf`): `skip_final_snapshot = true`, `multi_az = false`, `deletion_protection = false`, with the hardened production version left as a comment alongside.
- **No real `apply` is run:** all the infrastructure is defined and validated, but not applied to any AWS account.
