# Integration-test fixture: a generated AUTH token for the replication group under
# test, so the test never needs a real token or an existing RBAC user group.
# Created by the first run in tests/integration.tftest.hcl and destroyed after it.

terraform {
  required_version = ">= 1.11.0"

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

# ElastiCache AUTH tokens: 16-128 printable characters, no spaces, '@', '"' or '/'.
resource "random_password" "auth_token" {
  length  = 32
  special = false
}

output "auth_token" {
  description = "Generated AUTH token for the integration test."
  value       = random_password.auth_token.result
  sensitive   = true
}
