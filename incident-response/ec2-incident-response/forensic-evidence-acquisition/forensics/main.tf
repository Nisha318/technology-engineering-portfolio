variable "bucket_name" {
  type        = string
  nullable    = false
  description = "Globally unique evidence bucket name without account or personal identifiers."
  validation {
    condition     = can(regex("^pb02-evidence-[a-z0-9]{8,32}$", var.bucket_name))
    error_message = "Use pb02-evidence- followed by 8 to 32 lowercase letters or digits."
  }
}

variable "operator_role_arn" {
  type        = string
  nullable    = false
  description = "Approved Test investigator IAM role ARN including its full path."
  validation {
    condition     = can(regex("^arn:aws:iam::${var.expected_account_id}:role/[a-zA-Z0-9+=,.@_/-]+$", var.operator_role_arn))
    error_message = "Use an exact IAM role in the Test account."
  }
}

data "aws_caller_identity" "operator" {}

data "aws_iam_session_context" "operator" {
  arn = data.aws_caller_identity.operator.arn
  lifecycle {
    postcondition {
      condition     = self.issuer_arn == var.operator_role_arn && startswith(data.aws_caller_identity.operator.arn, "arn:aws:sts::${var.expected_account_id}:assumed-role/")
      error_message = "Verify the Test operator before applying bucket restrictions."
    }
  }
}

locals {
  original   = "original/cloudtrail/"
  results    = "results/"
  bucket_arn = "arn:aws:s3:::${var.bucket_name}"
}

resource "aws_s3_bucket" "evidence" {
  depends_on    = [data.aws_iam_session_context.operator]
  bucket        = var.bucket_name
  force_destroy = false
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_public_access_block" "evidence" {
  bucket                  = aws_s3_bucket.evidence.id
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "evidence" {
  bucket = aws_s3_bucket.evidence.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "evidence" {
  bucket = aws_s3_bucket.evidence.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "evidence" {
  bucket = aws_s3_bucket.evidence.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_policy" "evidence" {
  bucket     = aws_s3_bucket.evidence.id
  depends_on = [aws_s3_bucket_public_access_block.evidence]
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "RequireTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = [local.bucket_arn, "${local.bucket_arn}/*"]
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      },
      {
        Sid       = "InvestigatorDataOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = ["s3:*Object*", "s3:ListBucket", "s3:ListBucketVersions", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts"]
        Resource  = [local.bucket_arn, "${local.bucket_arn}/*"]
        Condition = { ArnNotEquals = { "aws:PrincipalArn" = var.operator_role_arn } }
      },
      {
        Sid       = "PreserveAcquisitions"
        Effect    = "Deny"
        Principal = "*"
        Action    = ["s3:DeleteObject", "s3:DeleteObjectVersion"]
        Resource  = [for prefix in ["original", "manifests", "configuration", "investigation"] : "${local.bucket_arn}/${prefix}/*"]
      }
    ]
  })
}

resource "aws_s3_bucket_lifecycle_configuration" "results" {
  depends_on = [aws_s3_bucket_versioning.evidence]
  bucket     = aws_s3_bucket.evidence.id
  rule {
    id     = "expire-query-results"
    status = "Enabled"
    filter {
      prefix = local.results
    }
    expiration {
      days = 7
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
    noncurrent_version_expiration {
      noncurrent_days = 1
    }
  }
}
