resource "aws_ecs_cluster" "this" {
  name = "${var.project_name}-${var.environment}"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-cluster"
  }
}

resource "aws_ecs_task_definition" "app" {
  family                   = var.project_name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.container_cpu
  memory                   = var.container_memory
  execution_role_arn       = aws_iam_role.task_execution.arn
  task_role_arn            = aws_iam_role.task.arn

  # Pin the platform explicitly for determinism. CI builds on ubuntu x86 produce
  # amd64 (X86_64), which is what Fargate expects here. Avoids "exec format
  # error" if the image were ever built on arm64 (e.g. Apple Silicon).
  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([
    {
      name = var.container_name
      # PLACEHOLDER image. The CI pipeline registers new revisions pointing at
      # the real git-SHA tag; aws_ecs_service ignores task_definition changes
      # (see below) so this initial value is never reverted onto the service.
      image     = "${aws_ecr_repository.app.repository_url}:bootstrap"
      essential = true

      portMappings = [
        {
          containerPort = var.container_port
        }
      ]

      environment = [
        { name = "DJANGO_DEBUG", value = "False" },
        # DJANGO_ALLOWED_HOSTS = "*" is safe here: ingress is constrained by the
        # ECS security group (accepts traffic only from the ALB SG) and the
        # private subnets, not by the Host header. The ALB health check reaches
        # the task by its ENI IP, which is why a wildcard host is needed.
        { name = "DJANGO_ALLOWED_HOSTS", value = "*" },
        { name = "WEB_CONCURRENCY", value = "3" },
      ]

      secrets = [
        { name = "DATABASE_URL", valueFrom = aws_secretsmanager_secret.db_url.arn },
        { name = "DJANGO_SECRET_KEY", valueFrom = aws_secretsmanager_secret.django_secret_key.arn },
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.app.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "ecs"
        }
      }
    }
  ])

  tags = {
    Name = "${var.project_name}-${var.environment}-task"
  }
}

resource "aws_ecs_service" "this" {
  name            = "${var.project_name}-${var.environment}"
  cluster         = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = aws_subnet.private[*].id
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.this.arn
    container_name   = var.container_name
    container_port   = var.container_port
  }

  # Don't register targets until the listener exists, otherwise the service
  # creation can race the listener.
  depends_on = [aws_lb_listener.http]

  # CRITICAL: the CI pipeline owns the task definition revision (it deploys the
  # real image). Without this, the next `terraform apply` would revert the
  # service back to the bootstrap task definition above.
  lifecycle {
    ignore_changes = [task_definition]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-service"
  }
}
