#!/bin/bash
set -euo pipefail

# ==============================================================================
# Verify S3 Materials Bucket & KMS Encryption
# ==============================================================================

BUCKET_NAME="${1:-}"
REGION="${AWS_REGION:-ap-southeast-1}"

if [ -z "$BUCKET_NAME" ]; then
  echo "Usage: $0 <BUCKET_NAME>"
  exit 1
fi

echo "============================================="
echo "Verifying S3 Bucket: $BUCKET_NAME ($REGION)"
echo "============================================="

# 1. Check Public Access Block
echo -n "[1/3] Checking Public Access Block... "
PAB=$(aws s3api get-public-access-block --bucket "$BUCKET_NAME" --region "$REGION" --query "PublicAccessBlockConfiguration.BlockPublicAcls" --output text 2>/dev/null || echo "FAILED")
if [ "$PAB" == "True" ]; then
  echo "PASS (BlockPublicAcls = True)"
else
  echo "WARN/FAIL ($PAB)"
fi

# 2. Check Versioning
echo -n "[2/3] Checking Bucket Versioning... "
VER=$(aws s3api get-bucket-versioning --bucket "$BUCKET_NAME" --region "$REGION" --query "Status" --output text 2>/dev/null || echo "Disabled")
if [ "$VER" == "Enabled" ]; then
  echo "PASS (Status = Enabled)"
else
  echo "WARN ($VER)"
fi

# 3. Check SSE-KMS Encryption
echo -n "[3/3] Checking Default SSE Encryption... "
ENC=$(aws s3api get-bucket-encryption --bucket "$BUCKET_NAME" --region "$REGION" --query "ServerSideEncryptionConfiguration.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm" --output text 2>/dev/null || echo "NONE")
if [ "$ENC" == "aws:kms" ]; then
  echo "PASS (SSEAlgorithm = aws:kms)"
else
  echo "RESULT ($ENC)"
fi

echo "============================================="
