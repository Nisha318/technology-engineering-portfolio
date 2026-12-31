variable "ami_id" {
  type        = string
  nullable    = false
  description = "Approved Amazon Linux 2023 x86_64 image pinned throughout the lab."
  validation {
    condition     = can(regex("^ami-[a-f0-9]{17}$", var.ami_id))
    error_message = "Supply the approved long-form AMI ID."
  }
}

data "aws_ami" "approved" {
  owners     = ["amazon"]
  name_regex = "^al2023-ami-2023[.].*-kernel-.*-x86_64$"
  filter {
    name   = "image-id"
    values = [var.ami_id]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
}

resource "aws_vpc" "lab" {
  cidr_block = "10.20.0.0/24"
  tags       = { Name = "pb02-isolated" }
}

resource "aws_subnet" "lab" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = "10.20.0.0/26"
  map_public_ip_on_launch = false
  tags                    = { Name = "pb02-private" }
}

resource "aws_route_table" "local_only" {
  vpc_id = aws_vpc.lab.id
  route  = []
  tags   = { Name = "pb02-local-only" }
}

resource "aws_route_table_association" "lab" {
  subnet_id      = aws_subnet.lab.id
  route_table_id = aws_route_table.local_only.id
}

# Manage empty rule sets explicitly, including the default outbound rule.
resource "aws_security_group" "lab" {
  for_each    = toset(["workload", "containment"])
  name        = "pb02-${each.key}"
  description = "PB-02 ${each.key} group for isolated API-only exercises"
  vpc_id      = aws_vpc.lab.id
  ingress     = []
  egress      = []
}

data "aws_kms_key" "ebs" {
  key_id = "alias/aws/ebs"
}

resource "aws_instance" "baseline" {
  depends_on                  = [aws_route_table_association.lab]
  ami                         = data.aws_ami.approved.id
  instance_type               = "t3.micro"
  ebs_optimized               = true
  subnet_id                   = aws_subnet.lab.id
  vpc_security_group_ids      = [aws_security_group.lab["workload"].id]
  associate_public_ip_address = false
  credit_specification {
    cpu_credits = "standard"
  }
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }
  root_block_device {
    kms_key_id            = data.aws_kms_key.ebs.arn
    encrypted             = true
    volume_size           = 8
    volume_type           = "gp3"
    delete_on_termination = true
    tags                  = merge(local.tags, { Name = "pb02-baseline-root" })
  }
  tags = { Name = "pb02-baseline", Scenario = "Legitimate" }
}

output "lab" {
  description = "Private identifiers for baseline verification and manual simulation."
  value = {
    vpc_id            = aws_vpc.lab.id
    subnet_id         = aws_subnet.lab.id
    workload_group    = aws_security_group.lab["workload"].id
    containment_group = aws_security_group.lab["containment"].id
    instance_id       = aws_instance.baseline.id
    volume_id         = aws_instance.baseline.root_block_device[0].volume_id
    ami_id            = data.aws_ami.approved.id
    root_device       = data.aws_ami.approved.root_device_name
    simulation_role   = aws_iam_role.simulation.arn
    simulation_name   = aws_iam_role.simulation.name
  }
}
