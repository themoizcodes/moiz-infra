# The DevOps EC2 lives in the default VPC. Peering lets it reach the app servers on
# private IPs, and lets their security groups reference the DevOps security group.
data "aws_vpc" "devops" {
  id = var.devops_vpc_id
}

data "aws_route_table" "devops_main" {
  vpc_id = var.devops_vpc_id

  filter {
    name   = "association.main"
    values = ["true"]
  }
}

resource "aws_vpc_peering_connection" "this" {
  vpc_id      = var.app_vpc_id
  peer_vpc_id = var.devops_vpc_id
  auto_accept = true
  tags        = { Name = "${var.name_prefix}-devops-peering" }
}

resource "aws_route" "app_to_devops" {
  route_table_id            = var.app_route_table_id
  destination_cidr_block    = data.aws_vpc.devops.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.this.id
}

resource "aws_route" "devops_to_app" {
  route_table_id            = data.aws_route_table.devops_main.id
  destination_cidr_block    = var.app_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.this.id
}
