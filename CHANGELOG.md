# Changelog

All notable changes to this module are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the module
follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Releases are cut automatically by `release-please` on merge to `main`,
driven by Conventional Commit prefixes (`feat:` → minor, `fix:`/`docs:`/`chore:` → patch,
`feat!:` or `BREAKING CHANGE:` footer → major).

## [1.1.0](https://github.com/devotica-labs/terraform-aws-elasticache-redis/compare/v0.1.0...v1.1.0) (2026-12-07)


### Features

* **elasticache-redis:** enterprise-grade security hardening v1.1.0 ([6f3969a](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/6f3969a33ec518b05c0072d7d192dfba60c14371))


### Miscellaneous Chores

* set release version ([38b23eb](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/38b23eba91a9b5d6d2aea632bf4c055664bc5779))

## [1.1.0] - 2026-12-07

### Security (Kumar Abhinav review — Priority Fix)
- **Auth enforcement**: Added `check "auth_required"` block that surfaces
  a plan-time warning when neither `auth_token` nor `user_group_ids` is set.
  Unauthenticated Redis violates PCI-DSS 8.2.1 and RBI CA-5. OPA policy
  `policies/redis.rego` turns this into a hard deny wherever the policy gate runs
  (not yet wired into this repository's CI — see SUMMARY.md).
- **OPA policy**: Added `policies/redis.rego` enforcing auth, encryption,
  TLS, required tags, and minimum snapshot retention (RBI data durability),
  with tests in `policies/redis_test.rego`.

### Changed
- Provider version constraint updated to `>= 6.44, < 7.0` (library standard).
- Terraform version constraint updated to `>= 1.11.0` (required for mock_provider tests).
  CI Terraform version raised from 1.9.5 to 1.11.4 to match.
- Tag merge order fixed: `ManagedBy` and `Module` tags are now last in the
  merge chain and cannot be overridden by `var.tags`.
- `auth_token` and `user_group_ids` descriptions now state that one of them is required.

### Tests
- Added `tests/mocks/aws.tfmock.hcl` for offline unit testing.
- Updated `mock_provider` to use mock source file.
- Added tests: `auth_token_satisfies_auth_requirement`,
  `user_group_satisfies_auth_requirement`, `module_tags_cannot_be_overridden`.
- Added negative tests `reject_no_authentication` and `reject_empty_user_group_list`
  (`expect_failures = [check.auth_required]`) and `disabled_module_skips_auth_requirement`.
- Unit and contract fixtures now set `user_group_ids`: under `terraform test` a failing
  check block fails the run, so unauthenticated fixtures would no longer pass.

## 0.1.0 (2026-06-22)


### Features

* native ElastiCache for Redis module (fintech-hardened, HA by default) ([7c6c655](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/7c6c655bcda2712e36724f4e2acedc9842fb63b2))

## [Unreleased]

### Added
- Initial module — a native (no external module dependencies) ElastiCache for
  Redis replication group with:
  - At-rest encryption (AWS-managed or customer KMS key) and in-transit TLS,
    both on by default.
  - Automatic failover + Multi-AZ + a 2-node default so HA works out of the box.
  - Redis Cluster (sharded) mode, RBAC user groups / AUTH token, automated
    snapshots with a 7-day default retention and optional final snapshot.
  - A dedicated security group (ingress from configured source SGs / CIDRs on
    the Redis port; all egress) — or bring your own.
  - Parameter group (create or BYO), slow-log / engine-log delivery, and
    optional CPU + freeable-memory CloudWatch alarms.
  - Native naming/tagging composed from `namespace`/`environment`/`stage`/`name`.
  - `examples/basic` + `examples/complete`, and unit/contract/integration
    `terraform test` suites.

### Deferred to later versions
- Serverless ElastiCache.
- Global datastore (cross-region replication).
- A `sample-infra/redis` consumer service.
