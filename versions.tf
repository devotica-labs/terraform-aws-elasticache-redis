terraform {
  # Library standard. This module itself needs >= 1.9 (variable validations that
  # refer to other variables) and >= 1.7 (mock_provider tests).
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.44, < 7.0"
    }
  }
}
