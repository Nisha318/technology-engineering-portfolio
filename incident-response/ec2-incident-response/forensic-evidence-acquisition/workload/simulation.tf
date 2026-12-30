variable "operator_role_arn" {
  type        = string
  nullable    = false
  description = "Existing Test operator IAM role including path, never an STS session ARN."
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
      error_message = "The active Test role must match the intended simulation operator."
    }
  }
}

resource "aws_iam_role" "simulation" {
  name_prefix          = "pb02-simulation-"
  max_session_duration = 3600
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { AWS = data.aws_iam_session_context.operator.issuer_arn }
    }]
  })
}

locals {
  ec2 = "arn:aws:ec2:${local.region}:${var.expected_account_id}"
  launch_tags = {
    "aws:RequestTag/Lab"      = "PB-02"
    "aws:RequestTag/Scenario" = "Simulation"
  }
}

# Future instance, interface and volume IDs are unknown at authorization time.
resource "aws_iam_role_policy" "launch" {
  name = "pb02-manual-launch"
  role = aws_iam_role.simulation.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # EC2 console list operations require wildcard resources.
        Sid    = "RegionalLaunchConsole"
        Effect = "Allow"
        Action = [
          "ec2:DescribeAvailabilityZones", "ec2:DescribeImages",
          "ec2:DescribeInstanceTypes", "ec2:DescribeInstanceTypeOfferings",
          "ec2:DescribeInstances", "ec2:DescribeInstanceStatus",
          "ec2:DescribeKeyPairs", "ec2:DescribeLaunchTemplates",
          "ec2:DescribeNetworkInterfaces", "ec2:DescribeSecurityGroups",
          "ec2:DescribeSubnets", "ec2:DescribeTags", "ec2:DescribeVolumes",
          "ec2:DescribeVpcs", "ec2:GetEbsEncryptionByDefault",
          "ec2:GetEbsDefaultKmsKeyId"
        ]
        Resource  = "*"
        Condition = { StringEquals = { "aws:RequestedRegion" = local.region } }
      },
      {
        Sid      = "ReadLabVpcSecurityGroups"
        Effect   = "Allow"
        Action   = "ec2:GetSecurityGroupsForVpc"
        Resource = aws_vpc.lab.arn
      },
      {
        Sid    = "PinnedInputs"
        Effect = "Allow"
        Action = "ec2:RunInstances"
        Resource = [
          "arn:aws:ec2:${local.region}::image/${var.ami_id}",
          aws_subnet.lab.arn,
          aws_security_group.lab["workload"].arn
        ]
      },
      {
        Sid      = "PrivateInterface"
        Effect   = "Allow"
        Action   = "ec2:RunInstances"
        Resource = "${local.ec2}:network-interface/*"
        Condition = {
          ArnEquals    = { "ec2:Subnet" = aws_subnet.lab.arn }
          BoolIfExists = { "ec2:AssociatePublicIpAddress" = "false" }
        }
      },
      {
        Sid      = "TaggedMicro"
        Effect   = "Allow"
        Action   = "ec2:RunInstances"
        Resource = "${local.ec2}:instance/*"
        Condition = {
          StringEquals = merge(local.launch_tags, {
            "ec2:InstanceType"       = "t3.micro"
            "ec2:MetadataHttpTokens" = "required"
          })
          Null = { "ec2:InstanceProfile" = "true" }
        }
      },
      {
        Sid      = "TaggedEncryptedDisk"
        Effect   = "Allow"
        Action   = "ec2:RunInstances"
        Resource = "${local.ec2}:volume/*"
        Condition = {
          StringEquals  = merge(local.launch_tags, { "ec2:VolumeType" = "gp3" })
          NumericEquals = { "ec2:VolumeSize" = "8" }
          Bool          = { "ec2:Encrypted" = "true" }
        }
      },
      {
        Sid      = "TagOnlyAtLaunch"
        Effect   = "Allow"
        Action   = "ec2:CreateTags"
        Resource = ["${local.ec2}:instance/*", "${local.ec2}:volume/*"]
        Condition = {
          StringEquals                = { "ec2:CreateAction" = "RunInstances" }
          "ForAllValues:StringEquals" = { "aws:TagKeys" = ["Lab", "Scenario", "Name"] }
        }
      }
    ]
  })
}
