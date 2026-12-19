variable "region" {
  type = string
}

variable "name" {
  description = "Student name, first part of every resource name"
  type        = string
}

variable "env" {
  type = string
}

variable "project" {
  type = string
}

variable "vpc_cidr" {
  description = "Must not overlap the default VPC (172.31.0.0/16)"
  type        = string
}

variable "public_subnet_cidrs" {
  type = list(string)
}

variable "private_subnet_cidrs" {
  type = list(string)
}

variable "app_instance_type" {
  type = string
}

variable "key_name" {
  description = "Existing EC2 key pair, created by scripts/create-devops-ec2.sh"
  type        = string
}

variable "devops_sg_name" {
  description = "Security group created by scripts/create-devops-ec2.sh"
  type        = string
}

variable "backend_port" {
  type = number
}

variable "db_port" {
  type = number
}

variable "db_instance_class" {
  type = string
}

variable "db_engine_version" {
  type = string
}

variable "db_name" {
  type = string
}

variable "db_username" {
  type = string
}

variable "db_password" {
  description = "Set through the TF_VAR_db_password environment variable, never in a file"
  type        = string
  sensitive   = true
  ephemeral   = true
}
