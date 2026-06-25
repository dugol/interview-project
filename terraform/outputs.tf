output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = aws_subnet.private[*].id
}

output "alb_sg_id" {
  description = "Security group ID for the ALB"
  value       = aws_security_group.alb.id
}

output "ecs_sg_id" {
  description = "Security group ID for the ECS tasks"
  value       = aws_security_group.ecs.id
}

output "rds_sg_id" {
  description = "Security group ID for the RDS instance"
  value       = aws_security_group.rds.id
}

output "rds_address" {
  description = "RDS instance endpoint hostname"
  value       = aws_db_instance.this.address
}

output "ecr_repository_url" {
  description = "URL of the ECR repository"
  value       = aws_ecr_repository.app.repository_url
}

output "db_url_secret_arn" {
  description = "ARN of the Secrets Manager secret holding DATABASE_URL"
  value       = aws_secretsmanager_secret.db_url.arn
}

# --- Compute / IAM (stage 5b) ---

output "alb_dns_name" {
  description = "Public DNS name of the application load balancer"
  value       = aws_lb.this.dns_name
}

output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = aws_ecs_cluster.this.name
}

output "ecs_service_name" {
  description = "Name of the ECS service"
  value       = aws_ecs_service.this.name
}

output "task_definition_family" {
  description = "Family of the ECS task definition"
  value       = aws_ecs_task_definition.app.family
}

output "container_name" {
  description = "Name of the application container"
  value       = var.container_name
}

output "task_execution_role_arn" {
  description = "ARN of the ECS task execution role"
  value       = aws_iam_role.task_execution.arn
}

output "task_role_arn" {
  description = "ARN of the ECS task role"
  value       = aws_iam_role.task.arn
}

output "github_deploy_role_arn" {
  description = "ARN of the role GitHub Actions assumes via OIDC to deploy"
  value       = aws_iam_role.github_deploy.arn
}

output "log_group_name" {
  description = "Name of the CloudWatch Logs group for the app"
  value       = aws_cloudwatch_log_group.app.name
}
