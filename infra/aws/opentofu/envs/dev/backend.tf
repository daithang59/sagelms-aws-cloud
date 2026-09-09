# --- Remote State Backend Configuration ---
# Sau khi apply infra/aws/opentofu/bootstrap thành công, điền s3_bucket_name vào bucket dưới đây.
terraform {
  backend "s3" {
    bucket         = "sagelms-tofu-state-900069968619-2652189e"
    key            = "dev/terraform.tfstate"
    region         = "ap-southeast-1"
    dynamodb_table = "sagelms-tofu-locks"
    encrypt        = true
  }
}
