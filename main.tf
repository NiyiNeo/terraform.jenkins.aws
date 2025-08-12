terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region  = "us-east-1"
  profile = "tf.admin"
}


#  VPC & Networking 
resource "aws_vpc" "jenkins_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "jenkins-vpc" }
}

resource "aws_subnet" "public_jsn" {
  vpc_id                  = aws_vpc.jenkins_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = true
  tags                    = { Name = "jenkins-public-jsn" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.jenkins_vpc.id
  tags   = { Name = "jenkins-igw" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.jenkins_vpc.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "jenkins-rt-public" }
}

resource "aws_route_table_association" "public_jsn" {
  subnet_id      = aws_subnet.public_jsn.id
  route_table_id = aws_route_table.public.id
}


# Security Group 
resource "aws_security_group" "jenkins_sg" {
  name        = "jenkins-sg"
  description = "Allow Jenkins on 8080 and SSH (22) from my public IP"
  vpc_id      = aws_vpc.jenkins_vpc.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Jenkins UI"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["75.73.183.9/32"] 
  }

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["75.73.183.9/32"] 
  }

  tags = { Name = "jenkins-sg" }
}


# Create the EC2 Instance
resource "aws_instance" "jenkins_ec2" {
  ami                         = "ami-0a7d80731ae1b2435" # Ubuntu 22.04 LTS us-east-1
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.public_jsn.id
  vpc_security_group_ids      = [aws_security_group.jenkins_sg.id]
  associate_public_ip_address = true
  key_name                    = "tf-admin-key"

  user_data_replace_on_change = true
  user_data                   = file("${path.module}/user_data.sh")

  tags = { Name = "jenkins-ec2" }
}


# Outputs
output "public_ip" { value = aws_instance.jenkins_ec2.public_ip }
output "public_dns" { value = aws_instance.jenkins_ec2.public_dns }

#S3 Bucket Creation
resource "aws_s3_bucket" "jenkins_s3" {
  bucket = "jenkins-artifacts-tf-22005"

  tags = {
    Name = "jenkins-artifacts-tf-22005"
  }
}

resource "aws_s3_bucket_public_access_block" "S3_Policy" {
    bucket = aws_s3_bucket.jenkins_s3.id
    block_public_acls = true
    block_public_policy = true
    ignore_public_acls = true
    restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "jenkins_s3" {
  bucket = aws_s3_bucket.jenkins_s3.id

  versioning_configuration {
    status = "Enabled"
  }
}