# Strong DB password. override_special is restricted to a URL/RDS-safe set:
# no @ : / or spaces, so it embeds cleanly in a DATABASE_URL without escaping
# and is accepted by RDS (which rejects /, @, ", and spaces in passwords).
resource "random_password" "db" {
  length           = 32
  special          = true
  override_special = "!#%*-_=+"
}

resource "aws_secretsmanager_secret" "db_url" {
  name        = "${var.project_name}-${var.environment}-db-url"
  description = "Full DATABASE_URL for the Django app"

  tags = {
    Name = "${var.project_name}-${var.environment}-db-url"
  }
}

resource "aws_secretsmanager_secret_version" "db_url" {
  secret_id = aws_secretsmanager_secret.db_url.id

  # Implicitly depends on aws_db_instance.this for .address. This is NOT a
  # cycle: the password comes from random_password.db, not from RDS, so RDS
  # does not depend on this secret.
  secret_string = "postgres://${var.db_username}:${random_password.db.result}@${aws_db_instance.this.address}:5432/${var.db_name}"
}

# Django SECRET_KEY. Unlike the DB password this never goes into a URL and is
# only consumed from Secrets Manager, so the full special-character set is fine.
resource "random_password" "secret_key" {
  length  = 50
  special = true
}

resource "aws_secretsmanager_secret" "django_secret_key" {
  name        = "${var.project_name}-${var.environment}-secret-key"
  description = "Django SECRET_KEY for the app"

  tags = {
    Name = "${var.project_name}-${var.environment}-secret-key"
  }
}

resource "aws_secretsmanager_secret_version" "django_secret_key" {
  secret_id     = aws_secretsmanager_secret.django_secret_key.id
  secret_string = random_password.secret_key.result
}
