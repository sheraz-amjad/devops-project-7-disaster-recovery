terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# DR VPC — mirrors primary layout
resource "aws_vpc" "dr" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "${var.project}-dr-vpc"
    Environment = "dr"
    DR_Role     = "standby"
  }
}

resource "aws_subnet" "dr_private" {
  count             = length(var.private_subnets)
  vpc_id            = aws_vpc.dr.id
  cidr_block        = var.private_subnets[count.index]
  availability_zone = var.azs[count.index]

  tags = {
    Name = "${var.project}-dr-private-${count.index + 1}"
  }
}

# Cross-region RDS read replica
resource "aws_db_instance" "dr_replica" {
  identifier          = "${var.project}-dr-replica"
  replicate_source_db = var.primary_db_arn
  instance_class      = var.db_instance_class

  vpc_security_group_ids = [aws_security_group.dr_db.id]
  db_subnet_group_name   = aws_db_subnet_group.dr.name

  multi_az            = false
  storage_encrypted   = true
  skip_final_snapshot = true

  tags = {
    DR_Role = "standby"
    RTO     = var.rto_target
    RPO     = var.rpo_target
  }
}

resource "aws_db_subnet_group" "dr" {
  name       = "${var.project}-dr"
  subnet_ids = aws_subnet.dr_private[*].id
}

resource "aws_security_group" "dr_db" {
  name_prefix = "${var.project}-dr-db-"
  vpc_id      = aws_vpc.dr.id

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

# DR S3 bucket — receives replicated data
resource "aws_s3_bucket" "dr" {
  bucket = "${var.project}-dr-${var.aws_region}"

  tags = {
    DR_Role = "standby"
  }
}

resource "aws_s3_bucket_versioning" "dr" {
  bucket = aws_s3_bucket.dr.id
  versioning_configuration {
    status = "Enabled"
  }
}
