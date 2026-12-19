region  = "ap-southeast-1"
name    = "moiz"
env     = "dev"
project = "hackathon-01"

vpc_cidr             = "10.10.0.0/16"
public_subnet_cidrs  = ["10.10.1.0/24", "10.10.2.0/24"]
private_subnet_cidrs = ["10.10.11.0/24", "10.10.12.0/24"]

app_instance_type = "t3.micro"
key_name          = "moiz-devops-key"
devops_sg_name    = "moiz-devops-sg"
backend_port      = 5000

db_port           = 3306
db_instance_class = "db.t4g.micro"
db_engine_version = "8.4"
db_name           = "taskboard"
db_username       = "taskboard"
