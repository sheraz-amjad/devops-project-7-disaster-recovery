variable "project" {
  type    = string
  default = "taskflow"
}

variable "aws_region" {
  type = string
}

variable "vpc_cidr" {
  type    = string
  default = "10.1.0.0/16"
}

variable "private_subnets" {
  type    = list(string)
  default = ["10.1.1.0/24", "10.1.2.0/24", "10.1.3.0/24"]
}

variable "azs" {
  type    = list(string)
  default = ["us-west-2a", "us-west-2b", "us-west-2c"]
}

variable "db_instance_class" {
  type    = string
  default = "db.t3.medium"
}

variable "primary_db_arn" {
  type = string
}

variable "rto_target" {
  type    = string
  default = "15m"
}

variable "rpo_target" {
  type    = string
  default = "1h"
}
