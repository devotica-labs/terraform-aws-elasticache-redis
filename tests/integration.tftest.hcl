# Integration tests — apply + assert + destroy.
# Requires real AWS credentials AND pre-existing private subnets in the VPC.
# Triggered via workflow_dispatch on integration.yml. Provisioning a
# replication group takes several minutes, so keep this lean.
#
# The region comes from the AWS_REGION environment variable. vpc_id, subnet_ids
# and allowed_security_group_ids come from TF_VAR_* (integration.yml); they are
# deliberately not set here, because file-level values override TF_VAR_*.
#
# Run manually:
#   AWS_REGION=<region> TF_VAR_vpc_id=<vpc-id> \
#   TF_VAR_subnet_ids='["<subnet-a>","<subnet-b>"]' \
#   TF_VAR_allowed_security_group_ids='["<sg-id>"]' \
#   terraform test -filter=tests/integration.tftest.hcl

provider "aws" {}

variables {
  namespace = "dvtca"
  stage     = "integ"
  name      = "redis"

  node_type    = "cache.t4g.micro"
  cluster_size = 2

  tags = { Environment = "dev", Ephemeral = "true" }
}

# Generates the AUTH token (tests/setup) so the auth precondition is satisfied.
run "setup" {
  command = apply

  module {
    source = "./tests/setup"
  }
}

run "apply_and_assert" {
  command = apply

  variables {
    auth_token = run.setup.auth_token
  }

  assert {
    condition     = aws_elasticache_replication_group.this[0].arn != ""
    error_message = "Replication group must be created."
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].at_rest_encryption_enabled == true
    error_message = "At-rest encryption must be on."
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].transit_encryption_enabled == true
    error_message = "In-transit encryption must be on."
  }
  assert {
    condition     = output.auth_token_set == true
    error_message = "The AUTH token must be configured on the replication group."
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].automatic_failover_enabled == true
    error_message = "Automatic failover must be on."
  }
}
