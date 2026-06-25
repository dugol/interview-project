# Remote state in S3. The values below are PLACEHOLDERS.
#
# Real usage: do NOT hardcode these. Pass them at init time, e.g.
#   terraform init \
#     -backend-config="bucket=my-tfstate-bucket" \
#     -backend-config="key=interview-api/dev/terraform.tfstate" \
#     -backend-config="region=us-east-1" \
#     -backend-config="dynamodb_table=my-tf-locks"
#
# CI / local validation does NOT need a real backend:
#   terraform init -backend=false
terraform {
  backend "s3" {
    bucket = "REPLACE_ME-tfstate-bucket"
    key    = "interview-api/dev/terraform.tfstate"
    region = "us-east-1"
  }
}
