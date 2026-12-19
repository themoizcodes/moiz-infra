variable "name" {
  description = "Full instance name, e.g. moiz-dev-frontend"
  type        = string
}

variable "role" {
  description = "Value of the Role tag, used by the pipelines to find the server"
  type        = string
}

variable "instance_type" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "security_group_id" {
  type = string
}

variable "key_name" {
  type = string
}

variable "associate_public_ip" {
  type    = bool
  default = true
}

variable "root_volume_gb" {
  type    = number
  default = 10
}
