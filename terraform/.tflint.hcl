plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

# Official AWS ruleset. Bump the version if `tflint --init` reports a newer one.
plugin "aws" {
  enabled = true
  version = "0.37.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
