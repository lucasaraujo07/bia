# IDs levantados por N0 em 2026-12-27 (ver README.md).

import {
  to = aws_ecs_service.bia
  id = "cluster-bia-canary/service-bia-alb-canary"
}

import {
  to = aws_lb.bia
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:loadbalancer/app/bia-alb/0a9353d96dae0a3a"
}

import {
  to = aws_lb_target_group.blue
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:targetgroup/tg-bia-blue/6836eb9a32c4d91d"
}

import {
  to = aws_lb_target_group.green
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:targetgroup/tb-bia-green/ea4388d494b6c419"
}

import {
  to = aws_lb_listener.http
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:listener/app/bia-alb/0a9353d96dae0a3a/5b82b0eaf54b20ed"
}

import {
  to = aws_lb_listener.https
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:listener/app/bia-alb/0a9353d96dae0a3a/543d02a6505b23d0"
}

import {
  to = aws_lb_listener_rule.test
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:listener-rule/app/bia-alb/0a9353d96dae0a3a/543d02a6505b23d0/5034e972a316d43c"
}

import {
  to = aws_security_group.alb
  id = "sg-0234c760a85142dd5"
}

import {
  to = aws_security_group.fargate
  id = "sg-0b1b594a5a0591d29"
}

import {
  to = aws_security_group.db
  id = "sg-0e29e351da44dc6b3"
}

import {
  to = aws_vpc_security_group_ingress_rule.alb_http
  id = "sgr-0267e87444ebcaf9a"
}

import {
  to = aws_vpc_security_group_ingress_rule.alb_https
  id = "sgr-035fe98a75fe4692a"
}

import {
  to = aws_vpc_security_group_ingress_rule.alb_https_cdn
  id = "sgr-04b3b0610ae2e7275"
}

import {
  to = aws_vpc_security_group_ingress_rule.fargate_from_alb
  id = "sgr-0c45ba8038a48436c"
}

import {
  to = aws_vpc_security_group_ingress_rule.db_from_dev
  id = "sgr-001b055e9e4fd2019"
}

import {
  to = aws_vpc_security_group_ingress_rule.db_from_ec2
  id = "sgr-0e5e8131415863a1d"
}

import {
  to = aws_vpc_security_group_ingress_rule.db_from_web
  id = "sgr-0dc3c46e8ecf0f55e"
}

import {
  to = aws_vpc_security_group_ingress_rule.db_from_fargate
  id = "sgr-0fb00ba0d8a65469f"
}

import {
  to = aws_vpc_security_group_egress_rule.alb_to_ec2
  id = "sgr-0dd83adf242e167be"
}

import {
  to = aws_vpc_security_group_egress_rule.alb_https
  id = "sgr-0a38f4246bb3e476a"
}

import {
  to = aws_vpc_security_group_egress_rule.alb_to_fargate
  id = "sgr-0d8707e05bfa849d9"
}

import {
  to = aws_vpc_security_group_egress_rule.fargate_all
  id = "sgr-0ee773ee585667794"
}

import {
  to = aws_vpc_security_group_egress_rule.db_all
  id = "sgr-03125bc2156c31b27"
}

import {
  to = aws_cloudwatch_metric_alarm.canary_5xx
  id = "bia-alb-canary-5xx"
}
