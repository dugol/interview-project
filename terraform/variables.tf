variable "project_name" {
  description = "Name prefix applied to all resources and tags"
  type        = string
  default     = "interview-api"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "az_count" {
  description = "Number of Availability Zones (and subnets per tier) to use"
  type        = number
  default     = 2
}

variable "db_name" {
  description = "Initial PostgreSQL database name"
  type        = string
  default     = "app"
}

variable "db_username" {
  description = "Master username for the RDS instance"
  type        = string
  default     = "appuser"
}

variable "db_engine_version" {
  description = "PostgreSQL major engine version"
  type        = string
  default     = "16"
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t4g.micro"
}

variable "db_allocated_storage" {
  description = "Allocated storage for RDS, in GiB"
  type        = number
  default     = 20
}

# --- Compute / IAM (stage 5b) ---

variable "github_repo" {
  description = "GitHub repository allowed to assume the deploy role, in owner/repo format"
  type        = string
  default     = "OWNER/REPO"
}

variable "container_cpu" {
  description = "Fargate task CPU units (256 = 0.25 vCPU)"
  type        = number
  default     = 256
}

variable "container_memory" {
  description = "Fargate task memory, in MiB"
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "Number of ECS service tasks to run"
  type        = number
  default     = 2
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention for the app log group, in days"
  type        = number
  default     = 14
}

variable "container_name" {
  description = "Name of the application container in the task definition"
  type        = string
  default     = "app"
}

variable "container_port" {
  description = "Port the application container listens on"
  type        = number
  default     = 8000
}
