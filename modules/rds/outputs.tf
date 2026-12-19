output "address" {
  description = "Hostname without the port"
  value       = aws_db_instance.this.address
}

output "endpoint" {
  value = aws_db_instance.this.endpoint
}
