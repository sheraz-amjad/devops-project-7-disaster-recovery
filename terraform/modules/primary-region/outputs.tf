output "vpc_id" {
  value = aws_vpc.primary.id
}

output "db_instance_arn" {
  value = aws_db_instance.primary.arn
}

output "db_endpoint" {
  value = aws_db_instance.primary.endpoint
}

output "s3_bucket_arn" {
  value = aws_s3_bucket.primary.arn
}

output "s3_bucket_id" {
  value = aws_s3_bucket.primary.id
}
