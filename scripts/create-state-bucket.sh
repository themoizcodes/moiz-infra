#!/usr/bin/env bash
# Creates the S3 bucket for Terraform remote state (must exist before terraform init).
# Safe to rerun. Locking uses Terraform's native S3 lockfile, so no DynamoDB table.
set -euo pipefail

NAME="${NAME:-moiz}"
PROJECT="${PROJECT:-hackathon-01}"
REGION="${REGION:-ap-southeast-1}"
export AWS_PAGER="" AWS_DEFAULT_REGION="$REGION"

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
BUCKET="${STATE_BUCKET:-$NAME-$PROJECT-tfstate-$ACCOUNT_ID}"

if ! aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  aws s3api create-bucket --bucket "$BUCKET" \
    --create-bucket-configuration "LocationConstraint=$REGION" >/dev/null
fi
aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-tagging --bucket "$BUCKET" --tagging \
  "TagSet=[{Key=Project,Value=$PROJECT},{Key=Student,Value=$NAME},{Key=Owner,Value=$NAME},{Key=Env,Value=devops},{Key=ManagedBy,Value=aws-cli}]"

echo "State bucket: $BUCKET"
