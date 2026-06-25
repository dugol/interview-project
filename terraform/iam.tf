# Shared trust policy for the two ECS roles: only the ECS tasks service may
# assume them. The aws:SourceAccount condition guards against the confused
# deputy problem by ensuring the assume request originates from this account.
# aws:SourceAccount (not aws:SourceArn) closes the cross-account vector without
# coupling the trust to the task's ARN.
locals {
  ecs_tasks_assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { Service = "ecs-tasks.amazonaws.com" }
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# --- Task execution role: used by the ECS agent to pull images, write logs,
# and inject secrets. Distinct from the task role (app runtime identity). ---
resource "aws_iam_role" "task_execution" {
  name               = "${var.project_name}-${var.environment}-task-execution"
  assume_role_policy = local.ecs_tasks_assume_role_policy

  tags = {
    Name = "${var.project_name}-${var.environment}-task-execution"
  }
}

resource "aws_iam_role_policy_attachment" "task_execution_managed" {
  role       = aws_iam_role.task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Allow pulling ONLY the two secrets this task injects. With the AWS-managed
# Secrets Manager key (aws/secretsmanager), GetSecretValue decrypts implicitly,
# so no separate kms:Decrypt permission is required. If a customer-managed CMK
# were used in the future, kms:Decrypt would be added scoped to that key's ARN
# (never "*").
resource "aws_iam_role_policy" "task_execution_secrets" {
  name = "${var.project_name}-${var.environment}-task-execution-secrets"
  role = aws_iam_role.task_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "secretsmanager:GetSecretValue"
        Resource = [
          aws_secretsmanager_secret.db_url.arn,
          aws_secretsmanager_secret.django_secret_key.arn,
        ]
      }
    ]
  })
}

# --- Task role: the app's runtime identity. Intentionally EMPTY (no policies)
# because the application makes no AWS API calls. Declared explicitly for least
# privilege rather than omitted/defaulted. ---
resource "aws_iam_role" "task" {
  name               = "${var.project_name}-${var.environment}-task"
  assume_role_policy = local.ecs_tasks_assume_role_policy

  tags = {
    Name = "${var.project_name}-${var.environment}-task"
  }
}

# --- GitHub Actions OIDC: lets the CI pipeline assume an AWS role without
# long-lived access keys. ---
# NOTE: if the account already has a GitHub OIDC provider, in real use this
# would be a `data "aws_iam_openid_connect_provider"` lookup instead of a
# `resource`, since only one provider per URL may exist per account.
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  thumbprint_list = [
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58a3a8518e8759bf075b76b750d4f2df264fcd",
  ]

  tags = {
    Name = "${var.project_name}-${var.environment}-github-oidc"
  }
}

# Trust policy: only the configured repo's main branch may assume this role,
# and only for the sts.amazonaws.com audience.
resource "aws_iam_role" "github_deploy" {
  name = "${var.project_name}-${var.environment}-github-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Action    = "sts:AssumeRoleWithWebIdentity"
        Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = "repo:${var.github_repo}:ref:refs/heads/main"
          }
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-${var.environment}-github-deploy"
  }
}

# Least-privilege deploy policy. Resource-level scoping is applied wherever the
# ECS/ECR API supports it; actions that only accept "*" are isolated into their
# own statements with comments.
resource "aws_iam_role_policy" "github_deploy" {
  name = "${var.project_name}-${var.environment}-github-deploy"
  role = aws_iam_role.github_deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # ECR auth token is account-wide; the API mandates resource "*".
        Sid      = "EcrAuth"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Sid    = "EcrPushPull"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
        ]
        Resource = aws_ecr_repository.app.arn
      },
      {
        # RegisterTaskDefinition / DescribeTaskDefinition do not support
        # resource-level permissions, so they must use "*".
        Sid    = "EcsTaskDefRegister"
        Effect = "Allow"
        Action = [
          "ecs:RegisterTaskDefinition",
          "ecs:DescribeTaskDefinition",
        ]
        Resource = "*"
      },
      {
        Sid    = "EcsServiceDeploy"
        Effect = "Allow"
        Action = [
          "ecs:UpdateService",
          "ecs:DescribeServices",
        ]
        # aws_ecs_service exposes its ARN via .id (there is no .arn attribute).
        Resource = aws_ecs_service.this.id
      },
      {
        Sid      = "EcsRunTask"
        Effect   = "Allow"
        Action   = "ecs:RunTask"
        Resource = "${aws_ecs_task_definition.app.arn_without_revision}:*"
      },
      {
        # DescribeTasks operates on ephemeral task ARNs that cannot be known in
        # advance, so it is scoped only by cluster via a condition.
        Sid      = "EcsDescribeTasks"
        Effect   = "Allow"
        Action   = "ecs:DescribeTasks"
        Resource = "*"
        Condition = {
          ArnEquals = {
            "ecs:cluster" = aws_ecs_cluster.this.arn
          }
        }
      },
      {
        # Required so the pipeline can register/run task definitions that
        # reference the task and execution roles. Restricted to those two ARNs
        # and to the ECS tasks service only.
        Sid    = "PassEcsRoles"
        Effect = "Allow"
        Action = "iam:PassRole"
        Resource = [
          aws_iam_role.task_execution.arn,
          aws_iam_role.task.arn,
        ]
        Condition = {
          StringEquals = {
            "iam:PassedToService" = "ecs-tasks.amazonaws.com"
          }
        }
      }
    ]
  })
}
