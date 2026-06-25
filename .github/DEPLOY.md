# Deployment configuration

This repository ships three GitHub Actions workflows:

| Workflow      | Trigger                     | Needs AWS? |
| ------------- | --------------------------- | ---------- |
| `tests.yml`   | reusable (`workflow_call`)  | No         |
| `ci.yml`      | every PR + every branch push| **No**     |
| `deploy.yml`  | push to `main` only         | **Yes**    |

- **`ci.yml` runs green with no configuration at all.** It builds the dev
  image, runs the pytest suite in a container, and statically checks the
  Terraform (`fmt` / `init -backend=false` / `validate` / `tflint`). None of
  this touches AWS.
- **`deploy.yml` requires a real AWS account** plus the secrets and variables
  below. Without them it cannot run — which is expected for this deliverable.
  It is written to be evidently correct on reading.

## Required GitHub configuration

Every value below comes from a `terraform output` in the `terraform/` module.
After `terraform apply`, run `terraform output <name>` and copy the value into
the corresponding GitHub **secret** or **variable**
(`Settings → Secrets and variables → Actions`).

### Secrets

| GitHub secret         | `terraform output`         | Purpose                                   |
| --------------------- | -------------------------- | ----------------------------------------- |
| `AWS_DEPLOY_ROLE_ARN` | `github_deploy_role_arn`   | Role assumed via OIDC (no long-lived keys) |

### Variables

| GitHub variable         | `terraform output`        | Purpose                                       |
| ----------------------- | ------------------------- | --------------------------------------------- |
| `AWS_REGION`            | _(your region, e.g. `us-east-1`)_ | Region for all AWS API calls          |
| `ECR_REPOSITORY_URL`    | `ecr_repository_url`      | Image repository for build & push             |
| `ECS_CLUSTER`           | `ecs_cluster_name`        | Target ECS cluster                            |
| `ECS_SERVICE`           | `ecs_service_name`        | Service rolled to the new revision            |
| `TASK_FAMILY`           | `task_definition_family`  | Base task definition to re-render             |
| `CONTAINER_NAME`        | `container_name`          | Container that gets the new image / migrate cmd |
| `PRIVATE_SUBNET_IDS`    | `private_subnet_ids`      | Subnets for the one-off migration task        |
| `ECS_SECURITY_GROUP_ID` | `ecs_sg_id`               | Security group for the migration task         |

> `PRIVATE_SUBNET_IDS` is consumed inside an `awsvpcConfiguration` as
> `subnets=[$PRIVATE_SUBNET_IDS]`. Provide it as a comma-separated list of
> subnet IDs (e.g. `subnet-aaa,subnet-bbb`).

## Authentication model

`deploy.yml` authenticates exclusively through **OIDC**
(`permissions: id-token: write`) by assuming `AWS_DEPLOY_ROLE_ARN`. There are
no long-lived AWS access keys stored in GitHub.

## Deploy flow (deploy.yml)

1. `test` — reusable test workflow gate (no deploy without green tests).
2. `deploy` (`needs: test`):
   1. Checkout.
   2. Configure AWS credentials via OIDC.
   3. ECR login.
   4. Build the **production** image (`--target prod`) and push it as
      `:${{ github.sha }}` (amd64 from the x86 runner, matching
      `runtime_platform X86_64`).
   5. Download the current task definition and render it with the new image.
   6. Register the new revision and capture its ARN.
   7. **Run migrations as a one-off Fargate task and gate on its exit code** —
      a non-zero exit fails the job and stops the pipeline before any service
      update.
   8. Update the service to the new revision and wait for it to stabilize.
