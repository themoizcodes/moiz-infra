variable "identifier" {
  type = string
}

variable "subnet_ids" {
  type = list(string)
}

variable "security_group_id" {
  type = string
}

variable "instance_class" {
  type = string
}

variable "engine_version" {
  type = string
}

variable "db_name" {
  type = string
}

variable "username" {
  type = string
}

variable "password" {
  description = "Master password. Ephemeral: never written to the plan file or the state"
  type        = string
  sensitive   = true
  ephemeral   = true
}

variable "password_version" {
  description = "Increase by 1 to apply a changed password"
  type        = number
  default     = 1
}

variable "skip_final_snapshot" {
  type    = bool
  default = false
}

variable "backup_retention_days" {
  type    = number
  default = 7
}
