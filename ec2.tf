###############################################################
# EC2 INSTANCE
###############################################################

resource "aws_instance" "main" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public_1.id
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]
  key_name               = aws_key_pair.main.key_name
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name

  # 10 GB root volume (C: equivalent)
  root_block_device {
    volume_type           = "gp3"
    volume_size           = 30
    delete_on_termination = true
    encrypted             = true

    tags = merge(local.common_tags, { Name = "${var.project}-root-vol" })
  }

  # Bootstrap: install Docker + pull all images + run containers
  user_data = base64encode(templatefile("${path.module}/userdata.sh", {
    project = var.project
  }))

  # Prevent accidental replacement when user_data changes
  lifecycle {
    ignore_changes = [ami]
    #ignore_changes = [user_data, ami]
  }

  metadata_options {
    http_tokens                 = "required"   # IMDSv2 enforced
    http_put_response_hop_limit = 1
    http_endpoint               = "enabled"
  }

  monitoring = true # Detailed CloudWatch metrics

  tags = merge(local.common_tags, { Name = "${var.project}-server" })
}

###############################################################
# ELASTIC IP (stable public IP)
###############################################################

resource "aws_eip" "main" {
  instance = aws_instance.main.id
  domain   = "vpc"

  tags = merge(local.common_tags, { Name = "${var.project}-eip" })

  depends_on = [aws_internet_gateway.igw]
}
