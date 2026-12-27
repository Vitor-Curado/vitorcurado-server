resource "aws_iam_instance_profile" "server" {
  name = "instanceRole"
  role = aws_iam_role.instance_role.name
}

resource "aws_instance" "server" {
  ami           = "ami-0fd18baf4f12f9160"
  instance_type = "t4g.small"
  key_name      = "prod-ca-central-1"

  subnet_id              = "subnet-038671457372fb0b0"
  vpc_security_group_ids = ["sg-0da92f3d1dd293a65"]

  iam_instance_profile = aws_iam_instance_profile.server.name

  ebs_optimized = true
  monitoring    = false

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "optional"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 10
    iops                  = 3000
    throughput            = 125
    encrypted             = false
    delete_on_termination = true
  }

  tags = {
    Name = "server"
  }
}
