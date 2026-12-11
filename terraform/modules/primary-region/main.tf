terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# VPC
resource "aws_vpc" "primary" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "${var.project}-primary-vpc"
    Environment = "primary"
    DR_Role     = "primary"
  }
}

resource "aws_subnet" "primary_private" {
  count             = length(var.private_subnets)
  vpc_id            = aws_vpc.primary.id
  cidr_block        = var.private_subnets[count.index]
  availability_zone = var.azs[count.index]

  tags = {
    Name = "${var.project}-primary-private-${count.index + 1}"
  }
}

resource "aws_subnet" "primary_public" {
  count                   = length(var.public_subnets)
  vpc_id                  = aws_vpc.primary.id
  cidr_block              = var.public_subnets[count.index]
  availability_zone       = var.azs[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project}-primary-public-${count.index + 1}"
  }
}

# RDS with cross-region read replica support
resource "aws_db_instance" "primary" {
  identifier     = "${var.project}-primary-db"
  engine         = "postgres"
  engine_version = "16.4"
  instance_class = var.db_instance_class

  allocated_storage     = 20
  max_allocated_storage = 100

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  multi_az               = true
  db_subnet_group_name   = aws_db_subnet_group.primary.name
  vpc_security_group_ids = [aws_security_group.db.id]

  backup_retention_period  = 7
  backup_window            = "03:00-04:00"
  maintenance_window       = "sun:04:00-sun:05:00"
  deletion_protection      = true
  storage_encrypted        = true
  copy_tags_to_snapshot    = true
  skip_final_snapshot      = false
  final_snapshot_identifier = "${var.project}-primary-final"

  tags = {
    DR_Role = "primary"
    RTO     = var.rto_target
    RPO     = var.rpo_target
  }
}

resource "aws_db_subnet_group" "primary" {
  name       = "${var.project}-primary"
  subnet_ids = aws_subnet.primary_private[*].id
}

resource "aws_security_group" "db" {
  name_prefix = "${var.project}-db-"
  vpc_id      = aws_vpc.primary.id

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# S3 with cross-region replication
resource "aws_s3_bucket" "primary" {
  bucket = "${var.project}-primary-${var.aws_region}"

  tags = {
    DR_Role = "primary"
  }
}

resource "aws_s3_bucket_versioning" "primary" {
  bucket = aws_s3_bucket.primary.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_replication_configuration" "primary" {
  depends_on = [aws_s3_bucket_versioning.primary]
  bucket     = aws_s3_bucket.primary.id
  role       = var.replication_role_arn

  rule {
    id     = "dr-replication"
    status = "Enabled"

    destination {
      bucket        = var.dr_bucket_arn
      storage_class = "STANDARD_IA"
    }
  }
}
