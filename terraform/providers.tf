provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

# Current account id, used to scope IAM trust conditions (aws:SourceAccount).
data "aws_caller_identity" "current" {}
