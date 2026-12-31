mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { arn = "arn:aws:sts::111111111111:assumed-role/TestOperator/lab" }
  }
  mock_data "aws_iam_session_context" {
    defaults = { issuer_arn = "arn:aws:iam::111111111111:role/TestOperator" }
  }
}

variables {
  expected_account_id = "111111111111"
  operator_role_arn   = "arn:aws:iam::111111111111:role/TestOperator"
  bucket_name         = "pb02-evidence-synthetic"
}

run "preservation" {
  command = plan
  assert {
    condition = (
      !aws_s3_bucket.evidence.force_destroy &&
      aws_s3_bucket_versioning.evidence.versioning_configuration[0].status == "Enabled" &&
      aws_s3_bucket_ownership_controls.evidence.rule[0].object_ownership == "BucketOwnerEnforced" &&
      one(one(aws_s3_bucket_server_side_encryption_configuration.evidence.rule).apply_server_side_encryption_by_default).sse_algorithm == "AES256" &&
      aws_s3_bucket_public_access_block.evidence.block_public_acls &&
      aws_s3_bucket_public_access_block.evidence.ignore_public_acls &&
      aws_s3_bucket_public_access_block.evidence.block_public_policy &&
      aws_s3_bucket_public_access_block.evidence.restrict_public_buckets
    )
    error_message = "Preserve private versioned SSE-S3 evidence."
  }
  assert {
    condition = (
      alltrue([for s in jsondecode(aws_s3_bucket_policy.evidence.policy).Statement : s.Effect == "Deny" && s.Principal == "*"]) &&
      one([for s in jsondecode(aws_s3_bucket_policy.evidence.policy).Statement : s.Condition.Bool["aws:SecureTransport"] if s.Sid == "RequireTLS"]) == "false" &&
      one([for s in jsondecode(aws_s3_bucket_policy.evidence.policy).Statement :
      contains(s.Action, "s3:DeleteObjectVersion") && contains(s.Action, "s3:DeleteObject") && contains(s.Resource, "${local.bucket_arn}/original/*") if s.Sid == "PreserveAcquisitions"])
    )
    error_message = "Require TLS and deny original and version deletion."
  }
  assert {
    condition = (
      aws_s3_bucket_lifecycle_configuration.results.rule[0].filter[0].prefix == "results/" &&
      output.investigation.results == "s3://${var.bucket_name}/results/" &&
      output.investigation.original_logs == "s3://${var.bucket_name}/original/cloudtrail/" &&
      aws_athena_workgroup.lab.configuration[0].enforce_workgroup_configuration &&
      aws_athena_workgroup.lab.configuration[0].bytes_scanned_cutoff_per_query == 104857600 &&
      aws_athena_workgroup.lab.configuration[0].result_configuration[0].encryption_configuration[0].encryption_option == "SSE_S3"
    )
    error_message = "Separate evidence from expiring encrypted results and cap query scans."
  }
}

run "reject_other_operator" {
  command = plan
  variables {
    operator_role_arn = "arn:aws:iam::111111111111:role/Other"
  }
  expect_failures = [data.aws_iam_session_context.operator]
}
