# Changelog

All notable changes to this module are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the module
follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Releases are cut automatically by `release-please` on merge to `main`,
driven by Conventional Commit prefixes (`feat:` → minor, `fix:`/`docs:`/`chore:` → patch,
`feat!:` or `BREAKING CHANGE:` footer → major).

## [0.2.0](https://github.com/devotica-labs/terraform-aws-elasticache-redis/compare/v0.1.0...v0.2.0) (2026-12-16)


### ⚠ BREAKING CHANGES

* callers must set auth_token (with transit_encryption_enabled = true) or a non-empty user_group_ids. at_rest_encryption_enabled and transit_encryption_enabled can no longer be false, and transit_encryption_mode must be null or "required" ("preferred" is refused). tags must include Environment set to "dev", "stage" or "prod" ("production" must become "prod"). The environment input now produces a Region tag instead of the Environment tag.

### Features

* **elasticache-redis:** enterprise-grade security hardening v1.1.0 ([6f3969a](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/6f3969a33ec518b05c0072d7d192dfba60c14371))
* enforce authentication, encryption and the Environment tag ([52189f7](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/52189f76c9515eed893513a0c9036f645d4f8c2e))


### Bug Fixes

* accept string booleans in plan JSON for the encryption rules ([4f397a3](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/4f397a333a84fcb6a2d7abd6ccb2d5ca2d9bbe8b))
* make the required-tags policy rule deny missing tags ([210d9b6](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/210d9b6f47d61fae7d70cd62d5715e85808558b4))
* treat a missing Environment tag as a validation failure ([64532e5](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/64532e56de582f90a09a162cf17f17933d703280))
* treat attributes unknown at plan time as set in the auth rule ([3e72e92](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/3e72e9265a10e026bdf974c18011ec0d9dc76f32))


### Miscellaneous Chores

* release as 0.2.0 ([915d146](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/915d146aecfb0f4b4484d2e463ad7dd8e726b751))
* set release version ([38b23eb](https://github.com/devotica-labs/terraform-aws-elasticache-redis/commit/38b23eba91a9b5d6d2aea632bf4c055664bc5779))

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
