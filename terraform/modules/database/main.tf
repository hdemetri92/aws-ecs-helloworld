# Restrict PostgreSQL connections to the ECS application security group.
resource "aws_security_group" "database" {
  name        = "${var.name}-database"
  description = "PostgreSQL ingress only from ECS application tasks"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from the application service"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [var.application_sg_id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.name}-database"
  }
}

# Register isolated database subnets so RDS can place its network interfaces there.
resource "aws_db_subnet_group" "this" {
  name       = "${var.name}-database"
  subnet_ids = var.database_subnet_ids

  tags = {
    Name = "${var.name}-database"
  }
}

# Keep PostgreSQL private, encrypted, and backed up; RDS manages the master secret.
resource "aws_db_instance" "this" {
  identifier                  = "${var.name}-postgres"
  engine                      = "postgres"
  engine_version              = var.engine_version
  instance_class              = var.instance_class
  allocated_storage           = 20
  max_allocated_storage       = 100
  storage_type                = "gp3"
  storage_encrypted           = true
  db_name                     = var.database_name
  username                    = var.master_username
  manage_master_user_password = true
  multi_az                    = var.multi_az
  db_subnet_group_name        = aws_db_subnet_group.this.name
  vpc_security_group_ids      = [aws_security_group.database.id]
  publicly_accessible         = false
  backup_retention_period     = 7
  auto_minor_version_upgrade  = true
  deletion_protection         = var.deletion_protection
  skip_final_snapshot         = var.skip_final_snapshot
  final_snapshot_identifier   = var.skip_final_snapshot ? null : "${var.name}-postgres-final"

  tags = {
    Name = "${var.name}-postgres"
  }
}
