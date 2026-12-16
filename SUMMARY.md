# terraform-aws-elasticache-redis — the next release Change Summary

Written for a lead architect or technical reviewer. Covers the security review, priority fix, and the supporting changes.

> **Later change:** `check "auth_required"` has since become a precondition on the replication group, so an unauthenticated group now fails `terraform plan`. The sections below describe the next release as released.

---

## The problem

With `auth_token = null` and `user_group_ids = null` (both defaults), the module created a replication group with **no authentication**. Anyone who could reach the port could read and write the cache. That is not acceptable for PCI-DSS or RBI-regulated workloads.

## What changed

### `check "auth_required"` (main.tf)
A check block asserts that at least one of `auth_token` or a non-empty `user_group_ids` is set (skipped when `enabled = false`). When neither is set, `terraform plan` prints a warning explaining the violation and how to fix it.

It is deliberately a **check block, not a precondition**:
- it shows in every plan, including for configurations where nothing is created yet;
- it does **not** block apply, so existing deployments that are being migrated to authentication are not broken mid-migration.

Consequence: on its own, the check warns but does not stop an unauthenticated deployment. The OPA policy below is **not** a hard stop either: the central policy pack that CI runs has no ElastiCache rules, and nothing in CI runs `policies/redis.rego` or `policies/*_test.rego` yet. In the next release nothing blocks an unauthenticated deployment.

### OPA policy `policies/redis.rego`
Five deny rules against the plan JSON:

| Rule | Denies when |
|---|---|
| 1 | Neither `auth_token` nor `user_group_ids` is set (also when the attributes are absent or the list is empty) |
| 2 | `at_rest_encryption_enabled` is not `true` |
| 3 | `transit_encryption_enabled` is not `true` |
| 4 | Tag `ManagedBy` or `Module` is missing |
| 5 | `snapshot_retention_limit` is below 7 |

Attributes are read with `object.get`, because plan JSON may omit an attribute or set it to `null`; a direct field access would make a rule undefined and it would silently not fire. `policies/redis_test.rego` tests every rule in both the violating and the compliant case.

**Not yet in CI.** This repository's CI calls the shared workflow, whose conftest job only loads the central policy pack (against `examples/basic` by default). `policies/redis.rego` therefore does not run in CI today. To make it a hard gate, add a module policy job (as in the other Devotica modules: `policy.yml` running `conftest verify` and `conftest test --namespace redis` against an offline example plan) — and give `examples/basic` an `auth_token` or `user_group_ids`, or the new rule will deny it.

### Tag merge order (naming.tf)
`ManagedBy = "devotica-terraform"` and `Module = "terraform-aws-elasticache-redis"` are now merged last, after `var.tags` and the identity tags, so callers cannot override them. Callers' other tags still pass through.

### Version constraints
`required_version >= 1.11.0` and `aws >= 6.44, < 7.0`, the library standard (mock_provider tests need >= 1.7, test overrides >= 1.11). CI's Terraform version was raised from 1.9.5 to 1.11.4; otherwise CI would fail on the new constraint.

### Tests
`tests/mocks/aws.tfmock.hcl` provides computed values for offline unit tests; the unit suite now uses it. New runs prove the positive cases — an AUTH token or an RBAC user group satisfies the requirement and is passed through, and module tags cannot be overridden — and the negative ones.

**Check blocks behave differently under `terraform test`:** in `plan`/`apply` a failing check is a warning, but in a test run it **fails the run**. So:
- The negative case is tested directly: `reject_no_authentication` and `reject_empty_user_group_list` use `expect_failures = [check.auth_required]`, and `disabled_module_skips_auth_requirement` confirms `enabled = false` is exempt.
- Every existing fixture (unit and contract) now sets `user_group_ids` (now `["example-test-user-group"]`); without authentication, the new check would fail all of them.

**`auth_token` and `user_group_ids` are mutually exclusive** in the AWS provider ("conflicts with"), so a replication group uses one or the other, never both. The AUTH-token test runs set `user_group_ids = null` for that reason; setting both fails the plan with a provider error.

---

## Follow-ups

- Wire `policies/` into CI (module policy job) so the auth rule is a hard gate.
- Add authentication to `examples/basic` so the example is compliant.
- `tests/integration.tftest.hcl` sits in the default `tests/` directory, so a plain `terraform test` with AWS credentials attempts a real deployment. Move it to `tests/integration/` (and run it with `-test-directory`), as done for terraform-aws-network-firewall.
- The integration test sets no authentication; it should set an `auth_token` or user group.
- CI still calls the shared workflow via the mutable `@v1` tag with `secrets: inherit` and `id-token: write`; apply the same hardening as the other modules.
- Citation check: PCI-DSS v4.0 8.2.1 covers unique user IDs; the authentication requirement is closer to 8.3.1. Confirm the RBI "CA-5" control reference against the framework document.

---

## What still needs a live AWS run

- An AUTH-token group and an RBAC user-group group, connecting over TLS with each.
- Migrating an existing unauthenticated group to authentication (`auth_token_update_strategy`, transit encryption `preferred` → `required`).
