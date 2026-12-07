package redis
import rego.v1

addr := "module.redis.aws_elasticache_replication_group.this[0]"

good_after := {
	"auth_token": "super-secret-token-minimum-16-chars",
	"user_group_ids": null,
	"at_rest_encryption_enabled": true,
	"transit_encryption_enabled": true,
	"snapshot_retention_limit": 7,
	"tags": {"ManagedBy": "devotica-terraform", "Module": "terraform-aws-elasticache-redis"},
}

rg(overrides) := {
	"address": addr, "type": "aws_elasticache_replication_group", "mode": "managed",
	"change": {"after": object.union(good_after, overrides)},
}

plan(overrides) := {"resource_changes": [rg(overrides)]}

test_compliant_plan_passes if {
	count(deny) == 0 with input as plan({})
}

# DENY 1 — authentication
test_no_auth_denied if {
	sprintf("DENY: %v — Redis has no authentication. Set auth_token or user_group_ids (PCI-DSS 8.2.1, RBI CA-5).", [addr]) in deny with input as plan({"auth_token": null, "user_group_ids": null})
}

test_no_auth_empty_user_groups_denied if {
	count([m | some m in deny; contains(m, "no authentication")]) == 1 with input as plan({"auth_token": null, "user_group_ids": []})
}

test_no_auth_attributes_absent_denied if {
	after := object.remove(good_after, ["auth_token", "user_group_ids"])
	count([m | some m in deny; contains(m, "no authentication")]) == 1 with input as {"resource_changes": [{"address": addr, "type": "aws_elasticache_replication_group", "mode": "managed", "change": {"after": after}}]}
}

test_auth_token_allowed if {
	count([m | some m in deny; contains(m, "no authentication")]) == 0 with input as plan({})
}

test_user_groups_allowed if {
	count([m | some m in deny; contains(m, "no authentication")]) == 0 with input as plan({"auth_token": null, "user_group_ids": ["ug-devotica-app-prod"]})
}

# DENY 2 — at-rest encryption
test_at_rest_disabled_denied if {
	sprintf("DENY: %v — at_rest_encryption_enabled must be true (PCI-DSS 3.5, RBI CSF).", [addr]) in deny with input as plan({"at_rest_encryption_enabled": false})
}

test_at_rest_enabled_allowed if {
	count([m | some m in deny; contains(m, "at_rest_encryption_enabled")]) == 0 with input as plan({})
}

# DENY 3 — in-transit encryption
test_transit_disabled_denied if {
	sprintf("DENY: %v — transit_encryption_enabled must be true (PCI-DSS 4.2.1, RBI CSF).", [addr]) in deny with input as plan({"transit_encryption_enabled": false})
}

test_transit_enabled_allowed if {
	count([m | some m in deny; contains(m, "transit_encryption_enabled")]) == 0 with input as plan({})
}

# DENY 4 — required tags
test_missing_managed_by_denied if {
	sprintf("DENY: %v — missing required tag: ManagedBy.", [addr]) in deny with input as plan({"tags": {"Module": "terraform-aws-elasticache-redis"}})
}

test_missing_all_tags_denied if {
	count([m | some m in deny; contains(m, "missing required tag")]) == 2 with input as plan({"tags": {}})
}

test_required_tags_present_allowed if {
	count([m | some m in deny; contains(m, "missing required tag")]) == 0 with input as plan({})
}

# DENY 5 — snapshot retention
test_short_snapshot_retention_denied if {
	sprintf("DENY: %v — snapshot_retention_limit must be >= 7 days (RBI data durability).", [addr]) in deny with input as plan({"snapshot_retention_limit": 1})
}

test_snapshot_retention_seven_allowed if {
	count([m | some m in deny; contains(m, "snapshot_retention_limit")]) == 0 with input as plan({"snapshot_retention_limit": 7})
}
