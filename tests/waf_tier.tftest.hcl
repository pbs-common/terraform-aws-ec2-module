# Plan-only tests for the WAF tier classification tag on the load balancer. The mocked provider
# means no AWS credentials are needed: run with `terraform test` from the repo root.

mock_provider "aws" {
  # The mock's random strings are not JSON, and IAM resources validate their policy documents.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  # The mock's random partition and account are not valid inside ARNs.
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
}

variables {
  organization    = "example"
  environment     = "dev"
  product         = "tftest-ec2"
  owner           = "plops"
  repo            = "https://github.com/pbs/terraform-aws-ec2-module.git"
  instance_type   = "m5.large"
  ami_id          = "ami-0123456789abcdef0"
  vpc_id          = "vpc-12345678"
  subnet_id       = "subnet-11111111"
  create_lb       = true
  public_subnets  = ["subnet-22222222", "subnet-44444444"]
  private_subnets = ["subnet-11111111", "subnet-33333333"]
  acm_arn         = "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012"
}

run "default_tier_is_protected" {
  command = plan
  assert {
    condition     = aws_lb.this[0].tags["pbs:waf-tier"] == "protected"
    error_message = "The load balancer must carry pbs:waf-tier = protected by default."
  }
}

run "read_only_is_accepted" {
  command = plan
  variables {
    waf_tier = "read-only"
  }
  assert {
    condition     = aws_lb.this[0].tags["pbs:waf-tier"] == "read-only"
    error_message = "The load balancer must carry the waf_tier it was given."
  }
}

run "other_values_are_refused" {
  command = plan
  variables {
    waf_tier = "unprotected"
  }
  expect_failures = [var.waf_tier]
}

run "caller_tags_cannot_override_the_tier" {
  command = plan
  variables {
    waf_tier = "read-only"
    tags     = { "pbs:waf-tier" = "bogus" }
  }
  assert {
    condition     = aws_lb.this[0].tags["pbs:waf-tier"] == "read-only"
    error_message = "Caller tags must not override pbs:waf-tier."
  }
}
