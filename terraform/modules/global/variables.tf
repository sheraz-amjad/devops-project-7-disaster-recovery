variable "project" {
  type    = string
  default = "taskflow"
}

variable "hosted_zone_id" {
  type = string
}

variable "domain_name" {
  type = string
}

variable "primary_endpoint" {
  type = string
}

variable "primary_alb_dns" {
  type = string
}

variable "primary_alb_zone_id" {
  type = string
}

variable "dr_alb_dns" {
  type = string
}

variable "dr_alb_zone_id" {
  type = string
}

variable "primary_bucket_arn" {
  type = string
}

variable "dr_bucket_arn" {
  type = string
}
