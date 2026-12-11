output "vpc_id" {
  value = aws_vpc.dr.id
}

output "dr_replica_endpoint" {
  value = aws_db_instance.dr_replica.endpoint
}

output "s3_bucket_arn" {
  value = aws_s3_bucket.dr.arn
}

output "s3_bucket_id" {
  value = aws_s3_bucket.dr.id
}
