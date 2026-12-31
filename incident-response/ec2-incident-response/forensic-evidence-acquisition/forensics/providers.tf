terraform {
  required_version = ">= 1.10.0, < 2.0.0"
  # Supply bucket and allowed_account_ids together from the private lab.tfbackend.
  backend "s3" {
    key          = "test/labs/pb-02/forensics/terraform.tfstate"
    region       = "us-east-1"
    profile      = "test-admin"
    encrypt      = true
    use_lockfile = true
  }
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "expected_account_id" {
  type        = string
  nullable    = false
  description = "Test account number from independent private inventory."
  validation {
    condition     = can(regex("^[0-9]{12}$", var.expected_account_id))
    error_message = "Supply a twelve-digit Test account number."
  }
}

locals {
  region = "us-east-1"
  tags = {
    Lab         = "PB-02"
    Environment = "test"
    ManagedBy   = "Terraform"
    Component   = "forensics"
  }
}

provider "aws" {
  region              = local.region
  profile             = "test-admin"
  allowed_account_ids = [var.expected_account_id]
  default_tags {
    tags = local.tags
  }
}
