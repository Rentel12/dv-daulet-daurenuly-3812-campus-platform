terraform {
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.100" }
  }
}
provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = { Project = local.id }
  }
}
locals {
  id = var.drill_id == "" ? "dv-daulet-daurenuly-3812" : "dv-daulet-daurenuly-3812-${var.drill_id}"
}
data "aws_caller_identity" "lab" {}
data "aws_ami" "linux" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-6.1-x86_64"]
  }
}
resource "aws_vpc" "lab" {
  cidr_block           = "10.130.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = local.id }
}
resource "aws_subnet" "zone" {
  for_each   = { public = "10.130.1.0/24", private = "10.130.2.0/24" }
  vpc_id     = aws_vpc.lab.id
  cidr_block = each.value
  tags       = { Name = "${local.id}-${each.key}" }
}
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "${local.id}-igw" }
}
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.lab.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "${local.id}-public" }
}
resource "aws_route_table_association" "web" {
  subnet_id      = aws_subnet.zone["public"].id
  route_table_id = aws_route_table.public.id
}
resource "aws_security_group" "web" {
  name        = "${local.id}-web"
  description = "Traefik only. Administration through SSM"
  vpc_id      = aws_vpc.lab.id
  ingress {
    description = "HTTP ingress"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  #trivy:ignore:AWS-0104
  egress {
    description = "Package repositories, AWS APIs and registries"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "aws_instance" "server" {
  depends_on                  = [aws_route_table_association.web]
  ami                         = data.aws_ami.linux.id
  instance_type               = "t3.large"
  subnet_id                   = aws_subnet.zone["public"].id
  associate_public_ip_address = true
  iam_instance_profile        = "LabInstanceProfile"
  vpc_security_group_ids      = [aws_security_group.web.id]
  user_data                   = file("${path.module}/bootstrap.sh")
  user_data_replace_on_change = true
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
  root_block_device {
    volume_size = 35
    volume_type = "gp3"
    encrypted   = true
  }
  tags = { Name = "${local.id}-k3s" }
}
resource "aws_ecr_repository" "app" {
  force_delete         = var.drill_id != ""
  name                 = local.id
  image_tag_mutability = "IMMUTABLE"
  image_scanning_configuration {
    scan_on_push = true
  }
}
# AWS Academy denies the object-lock read issued by aws_s3_bucket.
# Use the CLI for creation only. Keep policy and retention as provider resources.
resource "terraform_data" "bucket" {
  input = {
    bucket     = "${local.id}-${data.aws_caller_identity.lab.account_id}"
    disposable = var.drill_id != ""
  }
  triggers_replace = [local.id, data.aws_caller_identity.lab.account_id]
  provisioner "local-exec" {
    command = "aws s3api create-bucket --region us-east-1 --bucket ${self.input.bucket}"
  }
  provisioner "local-exec" {
    when    = destroy
    command = "aws s3 rb s3://${self.input.bucket} --region us-east-1 ${self.input.disposable ? "--force" : ""}"
  }
}
resource "aws_s3_bucket_public_access_block" "block" {
  bucket                  = terraform_data.bucket.output.bucket
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
resource "aws_s3_bucket_lifecycle_configuration" "expire" {
  bucket = terraform_data.bucket.output.bucket
  rule {
    id     = "expire-dumps"
    status = "Enabled"
    filter { prefix = "backups/" }
    expiration { days = 14 }
  }
}
resource "aws_secretsmanager_secret" "config" {
  name_prefix             = "${local.id}-"
  recovery_window_in_days = 7
}
output "node" { value = aws_instance.server.id }
output "url" { value = "http://${aws_instance.server.public_ip}" }
output "registry" { value = aws_ecr_repository.app.repository_url }
output "bucket" { value = terraform_data.bucket.output.bucket }
output "secret" { value = aws_secretsmanager_secret.config.name }
variable "drill_id" {
  description = "Unique run-attempt suffix for disposable automation stacks only"
  type        = string
  default     = ""
  validation {
    condition     = var.drill_id == "" || can(regex("^[0-9]+-[0-9]+$", var.drill_id))
    error_message = "Use a numeric Actions run and attempt."
  }
}
