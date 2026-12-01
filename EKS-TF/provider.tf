provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Environment = "Sandbox"
      ManagedBy   = "Terraform"
      project     = "End-to-End DevSecOps Kubernetes Project"
    }
  }
}