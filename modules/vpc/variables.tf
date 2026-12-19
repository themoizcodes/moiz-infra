variable "name_prefix" {
  description = "Prefix for resource names, e.g. moiz-dev"
  type        = string
}

variable "cidr_block" {
  type = string
}

variable "public_subnet_cidrs" {
  description = "One public subnet per CIDR, each in a different AZ"
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "One private subnet per CIDR, each in a different AZ"
  type        = list(string)
}
