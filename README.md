# moiz-infra

AWS infrastructure for the Taskboard DEV environment: the DevOps EC2 (AWS CLI script) and everything the app runs on (Terraform).

![Architecture](docs/architecture.png)

## Layout

| Path | Purpose |
|---|---|
| `scripts/create-devops-ec2.sh` | Key pair, security group, IAM role and DevOps EC2 |
| `scripts/create-state-bucket.sh` | S3 bucket for Terraform state |
| `modules/` | `vpc`, `vpc-peering`, `security-groups`, `ec2` (used for frontend and backend), `rds` |
| `envs/dev/` | DEV environment |
| `envs/prd/` | Placeholder for phase 2 |

## Prerequisites

AWS CLI v2 with credentials that can manage EC2, IAM and S3, Terraform 1.11 or newer, `curl` and `python3`.

## How to run

1. Create the state bucket and the DevOps EC2. Both scripts are safe to rerun.

   ```bash
   ./scripts/create-state-bucket.sh
   ./scripts/create-devops-ec2.sh
   ```

2. Configure the server with the `moiz-ansible` repo.
3. Run the `infra` job in Jenkins, review the plan and approve it. Outputs are archived with the build.

To run Terraform by hand:

```bash
cd envs/dev
export TF_VAR_db_password=...
terraform init -backend-config="bucket=moiz-hackathon-01-tfstate-$(aws sts get-caller-identity --query Account --output text)"
terraform plan -var-file=dev.tfvars
```

## Variables and credentials

| Name | Where |
|---|---|
| `db-password` | Jenkins credential, passed as `TF_VAR_db_password` |
| Everything else | `envs/dev/dev.tfvars` (no secrets) |

Jenkins uses the EC2 instance role, so no AWS keys are stored on the server.

## Design notes

- **DB password:** an ephemeral variable written to RDS through `password_wo`, so it is in neither the state nor the archived plan.
- **VPC peering:** the DevOps EC2 is in the default VPC. Peering lets the app security groups allow SSH and port 9100 from its security group only.
- **Jenkins port 8080:** open to the admin IP and GitHub's published webhook ranges.
- **Instance type:** `t3.small` with 4 GB swap, because the account's Free Tier plan does not allow `t3.medium`.
- **State locking:** S3 native lockfile.

## Teardown

1. Run the `infra` job with `DESTROY` ticked and approve it.
2. Terminate the DevOps EC2:

   ```bash
   aws ec2 terminate-instances --region ap-southeast-1 --instance-ids <instance id>
   ```

3. Delete the state bucket, `moiz-devops-sg`, `moiz-devops-key` and the `moiz-devops-role` role and instance profile.
