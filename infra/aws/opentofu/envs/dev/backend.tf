# --- Remote State Backend Configuration ---
# Sau khi apply infra/aws/opentofu/bootstrap thành công, điền s3_bucket_name vào bucket dưới đây.
# terraform {
#   backend "s3" {
#     bucket         = "sagelms-tofu-state-<ACCOUNT_ID>-<SUFFIX>"
#     key            = "dev/terraform.tfstate"
#     region         = "ap-southeast-1"
#     dynamodb_table = "sagelms-tofu-locks"
#     encrypt        = true
#   }
# }
