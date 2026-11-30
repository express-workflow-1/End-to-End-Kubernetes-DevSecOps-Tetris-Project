resource "aws_instance" "ec2" {
  ami           = data.aws_ami.ami.image_id
  instance_type = "t3a.2xlarge"
  #instance_type = "t3a.xlarge"
  key_name                    = var.key-name
  subnet_id                   = aws_subnet.public-subnet.id
  vpc_security_group_ids      = [aws_security_group.security-group.id]
  iam_instance_profile        = aws_iam_instance_profile.instance-profile.name
  user_data_replace_on_change = true # Forces Terraform to replace the instance whenever tools-install.sh bootstrap script changes!!
  root_block_device {
    volume_size = 30
    #volume_type = "gp3"
    encrypted = true
  }
  user_data = file("${path.module}/tools-install.sh")

  tags = {
    Name = var.instance-name
  }
}