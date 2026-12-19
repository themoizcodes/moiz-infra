#!/usr/bin/env bash
# D1: creates the DevOps EC2 (Jenkins + Prometheus + Grafana) using only the AWS CLI.
# Safe to rerun: existing resources are reused. Contains no secrets.
set -euo pipefail

NAME="${NAME:-moiz}"
PROJECT="${PROJECT:-hackathon-01}"
REGION="${REGION:-ap-southeast-1}"
INSTANCE_TYPE="${INSTANCE_TYPE:-t3.small}"
VOLUME_GB="${VOLUME_GB:-30}"

INSTANCE_NAME="$NAME-devops-ec2"
KEY_NAME="$NAME-devops-key"
KEY_FILE="${KEY_FILE:-$HOME/.ssh/$KEY_NAME.pem}"
SG_NAME="$NAME-devops-sg"
ROLE_NAME="$NAME-devops-role"

export AWS_PAGER="" AWS_DEFAULT_REGION="$REGION"
log() { echo "==> $*" >&2; }

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
STATE_BUCKET="${STATE_BUCKET:-$NAME-$PROJECT-tfstate-$ACCOUNT_ID}"

# Tags in the two formats the CLI expects
tag_spec() {
  echo "ResourceType=$1,Tags=[{Key=Name,Value=$2},{Key=Project,Value=$PROJECT},{Key=Student,Value=$NAME},{Key=Owner,Value=$NAME},{Key=Env,Value=devops},{Key=ManagedBy,Value=aws-cli}]"
}
IAM_TAGS=("Key=Project,Value=$PROJECT" "Key=Student,Value=$NAME" "Key=Owner,Value=$NAME"
          "Key=Env,Value=devops" "Key=ManagedBy,Value=aws-cli")

# --- 1. Key pair -------------------------------------------------------------
if aws ec2 describe-key-pairs --key-names "$KEY_NAME" >/dev/null 2>&1; then
  [ -f "$KEY_FILE" ] || { echo "Key pair $KEY_NAME exists in AWS but $KEY_FILE is missing" >&2; exit 1; }
  log "Key pair $KEY_NAME already exists"
else
  [ ! -e "$KEY_FILE" ] || { echo "$KEY_FILE already exists; refusing to overwrite" >&2; exit 1; }
  log "Creating key pair $KEY_NAME"
  mkdir -p "$(dirname "$KEY_FILE")"
  KEY_MATERIAL=$(aws ec2 create-key-pair --key-name "$KEY_NAME" --key-type ed25519 \
    --tag-specifications "$(tag_spec key-pair "$KEY_NAME")" --query KeyMaterial --output text)
  (umask 077; printf '%s\n' "$KEY_MATERIAL" > "$KEY_FILE")
  chmod 400 "$KEY_FILE"
fi

# --- 2. Security group (default VPC) -----------------------------------------
VPC_ID=$(aws ec2 describe-vpcs --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId' --output text)
[ "$VPC_ID" != "None" ] || { echo "No default VPC in $REGION" >&2; exit 1; }

SG_ID=$(aws ec2 describe-security-groups \
  --filters "Name=group-name,Values=$SG_NAME" "Name=vpc-id,Values=$VPC_ID" \
  --query 'SecurityGroups[0].GroupId' --output text)
if [ "$SG_ID" = "None" ]; then
  log "Creating security group $SG_NAME"
  SG_ID=$(aws ec2 create-security-group --group-name "$SG_NAME" --vpc-id "$VPC_ID" \
    --description "DevOps server - admin IP only" \
    --tag-specifications "$(tag_spec security-group "$SG_NAME")" --query GroupId --output text)
fi

allow() { # port cidr
  local out
  if out=$(aws ec2 authorize-security-group-ingress --group-id "$SG_ID" \
      --protocol tcp --port "$1" --cidr "$2" 2>&1); then
    log "Allowed $2 -> $1"
  elif [[ "$out" != *InvalidPermission.Duplicate* ]]; then
    echo "$out" >&2; return 1
  fi
}

MY_IP="${MY_IP:-$(curl -fsS https://checkip.amazonaws.com)}"
[[ "$MY_IP" =~ ^[0-9]+(\.[0-9]+){3}$ ]] || { echo "Could not detect public IPv4: '$MY_IP'" >&2; exit 1; }
for port in 22 8080 3000 9090; do allow "$port" "$MY_IP/32"; done

# GitHub's published webhook ranges may reach Jenkins only, so pushes trigger builds
HOOK_CIDRS=$(curl -fsS https://api.github.com/meta |
  python3 -c 'import json,sys; print("\n".join(c for c in json.load(sys.stdin)["hooks"] if ":" not in c))')
for cidr in $HOOK_CIDRS; do allow 8080 "$cidr"; done

# --- 3. IAM role + instance profile (no access keys on the server) -----------
if ! aws iam get-role --role-name "$ROLE_NAME" >/dev/null 2>&1; then
  log "Creating IAM role $ROLE_NAME"
  aws iam create-role --role-name "$ROLE_NAME" --tags "${IAM_TAGS[@]}" \
    --assume-role-policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"ec2.amazonaws.com"},"Action":"sts:AssumeRole"}]}' >/dev/null
fi
# What Terraform manages: EC2/VPC and RDS. Plus its own state bucket, nothing else.
for policy in AmazonEC2FullAccess AmazonRDSFullAccess; do
  aws iam attach-role-policy --role-name "$ROLE_NAME" --policy-arn "arn:aws:iam::aws:policy/$policy"
done
aws iam put-role-policy --role-name "$ROLE_NAME" --policy-name terraform-state --policy-document "{
  \"Version\": \"2012-10-17\",
  \"Statement\": [
    {\"Effect\": \"Allow\", \"Action\": \"s3:ListBucket\", \"Resource\": \"arn:aws:s3:::$STATE_BUCKET\"},
    {\"Effect\": \"Allow\", \"Action\": [\"s3:GetObject\", \"s3:PutObject\", \"s3:DeleteObject\"], \"Resource\": \"arn:aws:s3:::$STATE_BUCKET/*\"}
  ]}"
if ! aws iam get-instance-profile --instance-profile-name "$ROLE_NAME" >/dev/null 2>&1; then
  aws iam create-instance-profile --instance-profile-name "$ROLE_NAME" --tags "${IAM_TAGS[@]}" >/dev/null
  aws iam wait instance-profile-exists --instance-profile-name "$ROLE_NAME"
fi
if [ "$(aws iam get-instance-profile --instance-profile-name "$ROLE_NAME" \
      --query 'length(InstanceProfile.Roles)' --output text)" = "0" ]; then
  aws iam add-role-to-instance-profile --instance-profile-name "$ROLE_NAME" --role-name "$ROLE_NAME"
fi

# --- 4. EC2 instance ---------------------------------------------------------
INSTANCE_ID=$(aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=$INSTANCE_NAME" "Name=tag:Project,Values=$PROJECT" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
if [ "$INSTANCE_ID" = "None" ]; then
  AMI_ID=$(aws ssm get-parameter \
    --name /aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id \
    --query Parameter.Value --output text)
  log "Launching $INSTANCE_NAME ($INSTANCE_TYPE, $AMI_ID)"
  # A new instance profile takes a few seconds to become visible to EC2, so retry that error only
  for attempt in {1..12}; do
    if OUT=$(aws ec2 run-instances --image-id "$AMI_ID" --instance-type "$INSTANCE_TYPE" \
        --key-name "$KEY_NAME" --security-group-ids "$SG_ID" \
        --iam-instance-profile "Name=$ROLE_NAME" \
        --metadata-options HttpTokens=required,HttpEndpoint=enabled \
        --block-device-mappings "DeviceName=/dev/sda1,Ebs={VolumeSize=$VOLUME_GB,VolumeType=gp3,Encrypted=true,DeleteOnTermination=true}" \
        --tag-specifications "$(tag_spec instance "$INSTANCE_NAME")" "$(tag_spec volume "$INSTANCE_NAME")" \
        --query 'Instances[0].InstanceId' --output text 2>&1); then
      INSTANCE_ID=$OUT; break
    fi
    [[ "$OUT" == *"nvalid IAM Instance Profile"* && $attempt -lt 12 ]] || { echo "$OUT" >&2; exit 1; }
    sleep 5
  done
else
  log "Instance $INSTANCE_NAME already exists ($INSTANCE_ID)"
fi

aws ec2 wait instance-running --instance-ids "$INSTANCE_ID"
PUBLIC_IP=$(aws ec2 describe-instances --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)

echo "Instance ID : $INSTANCE_ID"
echo "Public IP   : $PUBLIC_IP"
echo "SSH         : ssh -i $KEY_FILE ubuntu@$PUBLIC_IP"
