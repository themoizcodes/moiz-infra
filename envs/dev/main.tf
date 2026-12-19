provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.project
      Student   = var.name
      Owner     = var.name
      Env       = var.env
      ManagedBy = "terraform"
    }
  }
}

locals {
  name_prefix = "${var.name}-${var.env}"
}

# Created by scripts/create-devops-ec2.sh, only looked up here
data "aws_security_group" "devops" {
  name = var.devops_sg_name
}

module "vpc" {
  source               = "../../modules/vpc"
  name_prefix          = local.name_prefix
  cidr_block           = var.vpc_cidr
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
}

module "vpc_peering" {
  source             = "../../modules/vpc-peering"
  name_prefix        = local.name_prefix
  app_vpc_id         = module.vpc.vpc_id
  app_vpc_cidr       = module.vpc.cidr_block
  app_route_table_id = module.vpc.public_route_table_id
  devops_vpc_id      = data.aws_security_group.devops.vpc_id
}

module "security_groups" {
  source       = "../../modules/security-groups"
  name_prefix  = local.name_prefix
  vpc_id       = module.vpc.vpc_id
  devops_sg_id = data.aws_security_group.devops.id
  backend_port = var.backend_port
  db_port      = var.db_port

  # A rule can only reference a security group in another VPC once they are peered
  depends_on = [module.vpc_peering]
}

module "frontend" {
  source            = "../../modules/ec2"
  name              = "${local.name_prefix}-frontend"
  role              = "frontend"
  instance_type     = var.app_instance_type
  subnet_id         = module.vpc.public_subnet_ids[0]
  security_group_id = module.security_groups.frontend_sg_id
  key_name          = var.key_name
}

module "backend" {
  source            = "../../modules/ec2"
  name              = "${local.name_prefix}-backend"
  role              = "backend"
  instance_type     = var.app_instance_type
  subnet_id         = module.vpc.public_subnet_ids[1]
  security_group_id = module.security_groups.backend_sg_id
  key_name          = var.key_name
}

module "rds" {
  source                = "../../modules/rds"
  identifier            = "${local.name_prefix}-rds"
  subnet_ids            = module.vpc.private_subnet_ids
  security_group_id     = module.security_groups.rds_sg_id
  instance_class        = var.db_instance_class
  engine_version        = var.db_engine_version
  db_name               = var.db_name
  username              = var.db_username
  password              = var.db_password
  skip_final_snapshot   = true
  backup_retention_days = 0
}
