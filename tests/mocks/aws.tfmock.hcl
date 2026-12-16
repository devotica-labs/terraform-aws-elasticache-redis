mock_resource "aws_security_group" {
  defaults = { id = "sg-0mock00000000000a" }
}
mock_resource "aws_vpc_security_group_ingress_rule" {
  defaults = { id = "sgr-0mock000000000001" }
}
mock_resource "aws_vpc_security_group_egress_rule" {
  defaults = { id = "sgr-0mock000000000002" }
}
mock_resource "aws_elasticache_subnet_group" {
  defaults = { name = "mock-subnet-group" }
}
mock_resource "aws_elasticache_parameter_group" {
  defaults = { name = "mock-pg", id = "mock-pg" }
}
mock_resource "aws_elasticache_replication_group" {
  defaults = {
    id                             = "mock-rg"
    arn                            = "arn:aws:elasticache:example-region-1:111122223333:replicationgroup:mock-rg"
    primary_endpoint_address       = "mock-rg.abc123.ng.0001.example.cache.amazonaws.com"
    reader_endpoint_address        = "mock-rg-ro.abc123.ng.0001.example.cache.amazonaws.com"
    configuration_endpoint_address = null
    member_clusters                = ["mock-rg-0001-001", "mock-rg-0001-002"]
    engine_version_actual          = "7.1.0"
  }
}
mock_resource "aws_cloudwatch_metric_alarm" {
  defaults = { id = "mock-alarm", arn = "arn:aws:cloudwatch:example-region-1:111122223333:alarm:mock-alarm" }
}
