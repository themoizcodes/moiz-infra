locals {
  app_sgs = {
    frontend = aws_security_group.frontend.id
    backend  = aws_security_group.backend.id
  }

  # SSH and node_exporter on both app servers
  devops_rules = merge([
    for name, sg_id in local.app_sgs : {
      "${name}-ssh"           = { sg_id = sg_id, port = 22 }
      "${name}-node-exporter" = { sg_id = sg_id, port = 9100 }
    }
  ]...)
}

resource "aws_security_group" "frontend" {
  name        = "${var.name_prefix}-frontend-sg"
  description = "Frontend: HTTP from the internet"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name_prefix}-frontend-sg" }
}

resource "aws_security_group" "backend" {
  name        = "${var.name_prefix}-backend-sg"
  description = "Backend: API from the frontend only"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name_prefix}-backend-sg" }
}

resource "aws_security_group" "rds" {
  name        = "${var.name_prefix}-rds-sg"
  description = "RDS: DB port from the backend only"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name_prefix}-rds-sg" }
}

# internet -> frontend
resource "aws_vpc_security_group_ingress_rule" "frontend_http" {
  for_each          = toset([for p in var.frontend_ports : tostring(p)])
  security_group_id = aws_security_group.frontend.id
  description       = "Web traffic"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}

# frontend -> backend
resource "aws_vpc_security_group_ingress_rule" "backend_api" {
  security_group_id            = aws_security_group.backend.id
  description                  = "API from frontend Nginx"
  referenced_security_group_id = aws_security_group.frontend.id
  ip_protocol                  = "tcp"
  from_port                    = var.backend_port
  to_port                      = var.backend_port
}

# backend -> RDS
resource "aws_vpc_security_group_ingress_rule" "rds_db" {
  security_group_id            = aws_security_group.rds.id
  description                  = "DB from backend"
  referenced_security_group_id = aws_security_group.backend.id
  ip_protocol                  = "tcp"
  from_port                    = var.db_port
  to_port                      = var.db_port
}

# DevOps EC2 -> app servers
resource "aws_vpc_security_group_ingress_rule" "devops" {
  for_each                     = local.devops_rules
  security_group_id            = each.value.sg_id
  description                  = "${each.key} from DevOps EC2"
  referenced_security_group_id = var.devops_sg_id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
}

# App servers need outbound access for packages; RDS gets no egress rule
resource "aws_vpc_security_group_egress_rule" "app_all" {
  for_each          = local.app_sgs
  security_group_id = each.value
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
