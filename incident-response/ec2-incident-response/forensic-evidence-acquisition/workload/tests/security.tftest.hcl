mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { arn = "arn:aws:sts::111111111111:assumed-role/TestOperator/lab" }
  }
  mock_data "aws_iam_session_context" {
    defaults = { issuer_arn = "arn:aws:iam::111111111111:role/TestOperator" }
  }
  mock_data "aws_ami" {
    defaults = { id = "ami-0123456789abcdef0", root_device_name = "/dev/xvda" }
  }
  mock_data "aws_kms_key" {
    defaults = { arn = "arn:aws:kms:us-east-1:111111111111:key/11111111-1111-1111-1111-111111111111" }
  }
  mock_resource "aws_vpc" {
    override_during = plan
    defaults        = { arn = "arn:aws:ec2:us-east-1:111111111111:vpc/vpc-test" }
  }
  mock_resource "aws_subnet" {
    override_during = plan
    defaults        = { arn = "arn:aws:ec2:us-east-1:111111111111:subnet/subnet-test" }
  }
  mock_resource "aws_security_group" {
    override_during = plan
    defaults        = { arn = "arn:aws:ec2:us-east-1:111111111111:security-group/sg-test" }
  }
}

variables {
  expected_account_id = "111111111111"
  operator_role_arn   = "arn:aws:iam::111111111111:role/TestOperator"
  ami_id              = "ami-0123456789abcdef0"
}

run "isolation" {
  command = plan
  assert {
    condition = (
      aws_vpc.lab.cidr_block == "10.20.0.0/24" &&
      aws_subnet.lab.cidr_block == "10.20.0.0/26" &&
      !aws_subnet.lab.map_public_ip_on_launch &&
      length(aws_route_table.local_only.route) == 0 &&
      length(aws_security_group.lab["containment"].ingress) == 0 &&
      length(aws_security_group.lab["containment"].egress) == 0
    )
    error_message = "Use local routing and empty containment rules."
  }
  assert {
    condition = (
      aws_instance.baseline.ami == var.ami_id &&
      aws_instance.baseline.instance_type == "t3.micro" &&
      !aws_instance.baseline.associate_public_ip_address &&
      aws_instance.baseline.credit_specification[0].cpu_credits == "standard" &&
      aws_instance.baseline.metadata_options[0].http_tokens == "required" &&
      aws_instance.baseline.root_block_device[0].encrypted &&
      aws_instance.baseline.root_block_device[0].kms_key_id == data.aws_kms_key.ebs.arn &&
      aws_instance.baseline.root_block_device[0].volume_size == 8 &&
      aws_instance.baseline.root_block_device[0].volume_type == "gp3"
    )
    error_message = "Unexpected baseline image, network, compute or disk settings."
  }
  assert {
    condition = (
      alltrue([for s in jsondecode(aws_iam_role_policy.launch.policy).Statement :
        s.Sid == "RegionalLaunchConsole" ? (
          s.Condition.StringEquals["aws:RequestedRegion"] == "us-east-1" &&
          alltrue([for a in s.Action : startswith(a, "ec2:Describe") || startswith(a, "ec2:GetEbs")])
        ) : contains(["ec2:RunInstances", "ec2:CreateTags"], s.Action) if s.Sid != "ReadLabVpcSecurityGroups"
      ]) &&
      one([for s in jsondecode(aws_iam_role_policy.launch.policy).Statement :
      s.Condition.BoolIfExists["ec2:AssociatePublicIpAddress"] == "false" && s.Condition.ArnEquals["ec2:Subnet"] == aws_subnet.lab.arn if s.Sid == "PrivateInterface"]) &&
      one([for s in jsondecode(aws_iam_role_policy.launch.policy).Statement :
      s.Condition.StringEquals["aws:RequestTag/Lab"] == "PB-02" && s.Condition.Null["ec2:InstanceProfile"] == "true" if s.Sid == "TaggedMicro"])
    )
    error_message = "Restrict simulation to private tagged launches with no instance profile."
  }
  assert {
    condition = one([for s in jsondecode(aws_iam_role_policy.launch.policy).Statement :
      s.Effect == "Allow" && s.Action == "ec2:GetSecurityGroupsForVpc" && s.Resource == aws_vpc.lab.arn
      if s.Sid == "ReadLabVpcSecurityGroups"
    ]) == true
    error_message = "Allow security group lookup only for the PB-02 VPC."
  }
  assert {
    condition = one([for s in jsondecode(aws_iam_role_policy.launch.policy).Statement :
      s.Effect == "Allow" &&
      toset(s.Resource) == toset([
        "arn:aws:ec2:us-east-1:${var.expected_account_id}:instance/*",
        "arn:aws:ec2:us-east-1:${var.expected_account_id}:volume/*"
      ]) &&
      s.Condition.StringEquals["ec2:CreateAction"] == "RunInstances" &&
      toset(s.Condition["ForAllValues:StringEquals"]["aws:TagKeys"]) == toset(["Lab", "Scenario", "Name"])
      if s.Action == "ec2:CreateTags"
    ]) == true
    error_message = "Allow only Lab, Scenario and Name on instances and volumes at launch."
  }
  assert {
    condition = alltrue([for sid in ["TaggedMicro", "TaggedEncryptedDisk"] :
      one([for s in jsondecode(aws_iam_role_policy.launch.policy).Statement :
        s.Action == "ec2:RunInstances" &&
        s.Condition.StringEquals["aws:RequestTag/Lab"] == "PB-02" &&
        s.Condition.StringEquals["aws:RequestTag/Scenario"] == "Simulation"
        if s.Sid == sid
      ]) == true
    ])
    error_message = "Both instance and volume launches must require the two lab tag values."
  }
}

run "reject_other_operator" {
  command = plan
  variables {
    operator_role_arn = "arn:aws:iam::111111111111:role/Other"
  }
  expect_failures = [data.aws_iam_session_context.operator]
}
