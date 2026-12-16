# Plan-only unit tests — no AWS credentials required. The module has no data
# sources; computed values come from the shared mock file.

mock_provider "aws" {
  source = "./tests/mocks"
}

variables {
  namespace                  = "dvtca"
  stage                      = "test"
  name                       = "unit"
  vpc_id                     = "vpc-00000000000000000"
  subnet_ids                 = ["subnet-aaaaaaaaaaaaaaaaa", "subnet-bbbbbbbbbbbbbbbbb"]
  allowed_security_group_ids = ["sg-00000000000000000"]

  # Every fixture is authenticated (the auth precondition refuses it otherwise) and
  # carries an allowed Environment tag (the tags validation refuses it otherwise).
  user_group_ids = ["example-test-user-group"]
  tags           = { Environment = "dev" }
}

run "replication_group_created" {
  command = plan
  assert {
    condition     = length(aws_elasticache_replication_group.this) == 1
    error_message = "Exactly one replication group must be planned."
  }
}

run "encryption_on_by_default" {
  command = plan
  assert {
    condition     = tostring(aws_elasticache_replication_group.this[0].at_rest_encryption_enabled) == "true"
    error_message = "At-rest encryption must be on by default."
  }
  assert {
    condition     = tostring(aws_elasticache_replication_group.this[0].transit_encryption_enabled) == "true"
    error_message = "In-transit encryption must be on by default."
  }
}

run "ha_on_by_default" {
  command = plan
  assert {
    condition     = aws_elasticache_replication_group.this[0].automatic_failover_enabled == true
    error_message = "Automatic failover must be on by default."
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].multi_az_enabled == true
    error_message = "Multi-AZ must be on by default."
  }
}

run "two_nodes_default" {
  command = plan
  assert {
    condition     = aws_elasticache_replication_group.this[0].num_cache_clusters == 2
    error_message = "Default cluster_size must be 2 (so failover is usable)."
  }
}

run "graviton_node_type_default" {
  command = plan
  assert {
    condition     = aws_elasticache_replication_group.this[0].node_type == "cache.t4g.micro"
    error_message = "Default node type must be the Graviton t4g class."
  }
}

run "snapshot_retention_default_7" {
  command = plan
  assert {
    condition     = aws_elasticache_replication_group.this[0].snapshot_retention_limit == 7
    error_message = "Default snapshot retention must be 7 days."
  }
}

run "apply_immediately_off_by_default" {
  command = plan
  assert {
    condition     = aws_elasticache_replication_group.this[0].apply_immediately == false
    error_message = "apply_immediately must default to false."
  }
}

run "security_group_created_with_one_ingress" {
  command = plan
  assert {
    condition     = length(aws_security_group.this) == 1
    error_message = "A security group must be created by default."
  }
  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.from_sg) == 1
    error_message = "One ingress rule per allowed source SG expected."
  }
}

run "byo_security_group_skips_creation" {
  command = plan
  variables {
    create_security_group         = false
    associated_security_group_ids = ["sg-0byob0byob0byob00"]
  }
  assert {
    condition     = length(aws_security_group.this) == 0
    error_message = "No security group should be created when create_security_group = false."
  }
}

run "kms_key_passthrough_when_set" {
  command = plan
  variables {
    kms_key_id = "arn:aws:kms:example-region-1:111122223333:key/abc"
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].kms_key_id == "arn:aws:kms:example-region-1:111122223333:key/abc"
    error_message = "The supplied KMS key must be passed through for at-rest encryption."
  }
}

run "subnet_and_parameter_group_created" {
  command = plan
  assert {
    condition     = length(aws_elasticache_subnet_group.this) == 1
    error_message = "A subnet group must be created."
  }
  assert {
    condition     = length(aws_elasticache_parameter_group.this) == 1
    error_message = "A parameter group must be created by default."
  }
}

run "auth_token_satisfies_auth_requirement" {
  command = plan
  variables {
    auth_token                 = "super-secret-token-minimum-16-chars"
    transit_encryption_enabled = true
    user_group_ids             = null # auth_token and user_group_ids are mutually exclusive in the provider
  }
  # The auth precondition must pass.
  assert {
    condition     = aws_elasticache_replication_group.this[0].auth_token == "super-secret-token-minimum-16-chars"
    error_message = "auth_token must be passed through to the replication group."
  }
}

run "user_group_satisfies_auth_requirement" {
  command = plan
  variables {
    user_group_ids = ["example-prod-user-group"]
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].user_group_ids == toset(["example-prod-user-group"])
    error_message = "user_group_ids must be passed through to the replication group."
  }
}

run "module_tags_cannot_be_overridden" {
  command = plan
  variables {
    auth_token                 = "super-secret-token-minimum-16-chars"
    transit_encryption_enabled = true
    user_group_ids             = null # auth_token and user_group_ids are mutually exclusive in the provider
    tags = {
      Environment = "dev"
      ManagedBy   = "attacker"
      Module      = "attacker"
      custom      = "my-value"
    }
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].tags["ManagedBy"] == "devotica-terraform"
    error_message = "ManagedBy tag must not be overridable by var.tags."
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].tags["Module"] == "terraform-aws-elasticache-redis"
    error_message = "Module tag must not be overridable by var.tags."
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].tags["custom"] == "my-value"
    error_message = "Custom caller tags must pass through."
  }
}

# ---------------------------------------------------------------------------
# Authentication — precondition on the replication group
# ---------------------------------------------------------------------------
run "reject_no_authentication" {
  command = plan
  variables {
    auth_token     = null
    user_group_ids = null
  }
  expect_failures = [aws_elasticache_replication_group.this]
}

run "reject_empty_user_group_list" {
  command = plan
  variables {
    auth_token     = null
    user_group_ids = []
  }
  expect_failures = [aws_elasticache_replication_group.this]
}

run "disabled_module_skips_auth_requirement" {
  command = plan
  variables {
    enabled        = false
    auth_token     = null
    user_group_ids = null
  }
  assert {
    condition     = length(aws_elasticache_replication_group.this) == 0
    error_message = "enabled = false must create nothing and not require authentication."
  }
}

# auth_token with transit off is refused, so the token is never dropped silently.
# The transit_encryption_enabled validation is the guard that reports: Terraform does
# not evaluate the auth_token validation (or the precondition) once a variable it
# references has failed its own validation. Those two stay as defence in depth.
run "reject_auth_token_without_transit" {
  command = plan
  variables {
    auth_token                 = "super-secret-token-minimum-16-chars"
    transit_encryption_enabled = false
    user_group_ids             = null
  }
  expect_failures = [var.transit_encryption_enabled]
}

# ---------------------------------------------------------------------------
# Encryption — variable validations
# ---------------------------------------------------------------------------
run "reject_transit_encryption_disabled" {
  command = plan
  variables {
    transit_encryption_enabled = false
  }
  expect_failures = [var.transit_encryption_enabled]
}

run "reject_at_rest_encryption_disabled" {
  command = plan
  variables {
    at_rest_encryption_enabled = false
  }
  expect_failures = [var.at_rest_encryption_enabled]
}

run "reject_transit_mode_preferred" {
  command = plan
  variables {
    transit_encryption_mode = "preferred"
  }
  expect_failures = [var.transit_encryption_mode]
}

run "transit_mode_required_allowed" {
  command = plan
  variables {
    transit_encryption_mode = "required"
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].transit_encryption_mode == "required"
    error_message = "transit_encryption_mode = \"required\" must be passed through."
  }
}

run "transit_mode_unset_allowed" {
  command = plan
  assert {
    condition     = aws_elasticache_replication_group.this[0].transit_encryption_enabled == true
    error_message = "With transit_encryption_mode unset, transit encryption must still be on."
  }
}

# ---------------------------------------------------------------------------
# Environment tag — validation on var.tags
# ---------------------------------------------------------------------------
run "reject_environment_production" {
  command = plan
  variables {
    tags = { Environment = "production" }
  }
  expect_failures = [var.tags]
}

run "reject_missing_environment_tag" {
  command = plan
  variables {
    tags = { Project = "example" }
  }
  expect_failures = [var.tags]
}

run "environment_dev_allowed" {
  command = plan
  variables {
    tags = { Environment = "dev" }
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].tags["Environment"] == "dev"
    error_message = "Environment = dev must be accepted and applied."
  }
}

run "environment_stage_allowed" {
  command = plan
  variables {
    tags = { Environment = "stage" }
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].tags["Environment"] == "stage"
    error_message = "Environment = stage must be accepted and applied."
  }
}

run "environment_prod_allowed" {
  command = plan
  variables {
    tags = { Environment = "prod" }
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].tags["Environment"] == "prod"
    error_message = "Environment = prod must be accepted and applied."
  }
}

# The environment input is a name segment (e.g. a short region code). It goes to the
# Region tag and must not overwrite the caller's Environment tag.
run "environment_input_sets_region_tag_only" {
  command = plan
  variables {
    environment = "example"
    tags        = { Environment = "prod" }
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].tags["Environment"] == "prod"
    error_message = "The environment input must not overwrite the caller's Environment tag."
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].tags["Region"] == "example"
    error_message = "The environment input must be applied as the Region tag."
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].replication_group_id == "dvtca-example-test-unit"
    error_message = "The environment input must still be part of the composed name."
  }
}
