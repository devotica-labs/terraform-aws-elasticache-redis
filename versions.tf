terraform {
  # Library standard. check blocks (main.tf) need >= 1.5, lifecycle preconditions
  # >= 1.3, mock_provider tests >= 1.7, and override_resource in tests >= 1.11.
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.44, < 7.0"
    }
  }
}
