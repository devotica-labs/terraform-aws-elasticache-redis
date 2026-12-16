# Evaluate against `terraform show -json` plan output:
#   conftest test plan.json --policy policies --namespace redis
package redis
import rego.v1

required_tags := {"ManagedBy", "Module"}

# Matches the validation on var.tags in naming.tf.
allowed_environments := {"dev", "stage", "prod"}

resources := [rc |
	some rc in input.resource_changes
	rc.mode == "managed"
	rc.change.after != null
]

replication_groups := [rc | some rc in resources; rc.type == "aws_elasticache_replication_group"]

# Plan JSON may omit an attribute or set it to null. Reading through object.get keeps
# the rules defined in both cases — a direct field access on a missing attribute makes
# the rule undefined, so it would silently not fire.
user_group_count(after) := count(groups) if {
	groups := object.get(after, "user_group_ids", null)
	groups != null
} else := 0

# A value only known at apply (e.g. a token or user group created in the same run) is
# left out of change.after and marked true in change.after_unknown. A missing or null
# attribute that is NOT marked unknown is genuinely unset.
unknown(rg, key) if object.get(object.get(rg.change, "after_unknown", {}), key, false) == true

# Any unknown tag value makes the whole tags map unknown in plan JSON; a single tag
# can also be marked unknown on its own.
tag_unknown(rg, _) if unknown(rg, "tags")

tag_unknown(rg, tag) if {
	tags_unknown := object.get(object.get(rg.change, "after_unknown", {}), "tags", {})
	is_object(tags_unknown)
	object.get(tags_unknown, tag, false) == true
}

# Unknown counts as set: the module's auth precondition re-checks the real value at apply.
auth_set(rg) if object.get(rg.change.after, "auth_token", null) != null

auth_set(rg) if user_group_count(rg.change.after) > 0

auth_set(rg) if unknown(rg, "auth_token")

auth_set(rg) if unknown(rg, "user_group_ids")

# DENY 1: No authentication — neither auth_token nor user_group_ids set
deny contains msg if {
	some rg in replication_groups
	not auth_set(rg)
	msg := sprintf(
		"DENY: %v — Redis has no authentication. Set auth_token or user_group_ids (PCI-DSS 8.2.1, RBI CA-5).",
		[rg.address],
	)
}

# AWS provider 6.x reports some boolean flags as strings in plan JSON:
# at_rest_encryption_enabled is "true", transit_encryption_enabled is true.
# Accept both forms; anything else (false, "false", null, absent) is off.
# An unknown flag is not denied at plan: the module's variable validations require
# true and Terraform enforces them at apply, once the value is known.
flag_on(after, key) if object.get(after, key, false) in {true, "true"}

# DENY 2: at_rest_encryption_enabled must be true
deny contains msg if {
	some rg in replication_groups
	not flag_on(rg.change.after, "at_rest_encryption_enabled")
	not unknown(rg, "at_rest_encryption_enabled")
	msg := sprintf(
		"DENY: %v — at_rest_encryption_enabled must be true (PCI-DSS 3.5, RBI CSF).",
		[rg.address],
	)
}

# DENY 3: transit_encryption_enabled must be true
deny contains msg if {
	some rg in replication_groups
	not flag_on(rg.change.after, "transit_encryption_enabled")
	not unknown(rg, "transit_encryption_enabled")
	msg := sprintf(
		"DENY: %v — transit_encryption_enabled must be true (PCI-DSS 4.2.1, RBI CSF).",
		[rg.address],
	)
}

# A tag counts as set only when it is a non-empty string. `not object.get(..., null)`
# would never fire: null is a value in Rego, not false.
tag_set(after, tag) if {
	value := object.get(object.get(after, "tags", {}), tag, null)
	is_string(value)
	value != ""
}

# DENY 4: Required tags
deny contains msg if {
	some rg in replication_groups
	some tag in required_tags
	not tag_set(rg.change.after, tag)
	not tag_unknown(rg, tag) # ManagedBy and Module are module constants, present at apply
	msg := sprintf(
		"DENY: %v — missing required tag: %v.",
		[rg.address, tag],
	)
}

# DENY 5: snapshot_retention_limit must be >= 7
# An unknown value is still denied: nothing in the module enforces >= 7 at apply.
deny contains msg if {
	some rg in replication_groups
	object.get(rg.change.after, "snapshot_retention_limit", 0) < 7
	msg := sprintf(
		"DENY: %v — snapshot_retention_limit must be >= 7 days (RBI data durability).",
		[rg.address],
	)
}

# DENY 6: Environment tag must be dev, stage or prod
deny contains msg if {
	some rg in replication_groups
	not object.get(object.get(rg.change.after, "tags", {}), "Environment", null) in allowed_environments
	not tag_unknown(rg, "Environment") # the var.tags validation checks the value at apply
	msg := sprintf(
		"DENY: %v — tag Environment must be one of dev, stage, prod.",
		[rg.address],
	)
}
