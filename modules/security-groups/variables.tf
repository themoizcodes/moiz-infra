variable "name_prefix" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "devops_sg_id" {
  description = "Security group of the DevOps EC2: the only source for SSH and node_exporter"
  type        = string
}

variable "frontend_ports" {
  description = "Ports the frontend exposes to the internet"
  type        = set(number)
  default     = [80]
}

variable "backend_port" {
  type = number
}

variable "db_port" {
  type = number
}
