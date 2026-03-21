terraform {
  backend "s3" {
    bucket         = "gitlab-tf-state-aditya"  # your bucket name
    key            = "docker-stack/terraform.tfstate"
    region         = "ap-south-1"
    encrypt        = true
    dynamodb_table = "gitlab-tf-locks"
  }
}
