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

  # Every fixture is authenticated: the auth_required check fails a test run otherwise.
  user_group_ids = ["ug-devotica-test"]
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
    kms_key_id = "arn:aws:kms:ap-south-1:111122223333:key/abc"
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].kms_key_id == "arn:aws:kms:ap-south-1:111122223333:key/abc"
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
  # check block "auth_required" must not fire (condition passes)
  assert {
    condition     = aws_elasticache_replication_group.this[0].auth_token == "super-secret-token-minimum-16-chars"
    error_message = "auth_token must be passed through to the replication group."
  }
}

run "user_group_satisfies_auth_requirement" {
  command = plan
  variables {
    user_group_ids = ["ug-devotica-app-prod"]
  }
  assert {
    condition     = aws_elasticache_replication_group.this[0].user_group_ids == toset(["ug-devotica-app-prod"])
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
      ManagedBy = "attacker"
      Module    = "attacker"
      custom    = "my-value"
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

# Negative case: under `terraform test` a failing check block fails the run, so the
# missing-authentication warning can be asserted directly.
run "reject_no_authentication" {
  command = plan
  variables {
    auth_token     = null
    user_group_ids = null
  }
  expect_failures = [check.auth_required]
}

run "reject_empty_user_group_list" {
  command = plan
  variables {
    auth_token     = null
    user_group_ids = []
  }
  expect_failures = [check.auth_required]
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
