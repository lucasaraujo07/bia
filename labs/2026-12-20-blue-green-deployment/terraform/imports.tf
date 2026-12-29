# IDs levantados por N0 em 2026-12-20 (ver README.md, seção Recursos).

# --- ECS
import {
  to = aws_ecs_service.bia
  id = "cluster-bia-alb/service-bia-alb-bg"
}

# --- ALB
import {
  to = aws_lb.bia
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:loadbalancer/app/bia-alb/0a9353d96dae0a3a"
}
import {
  to = aws_lb_target_group.a
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:targetgroup/tg-bia-a/da231725d9499a2f"
}
import {
  to = aws_lb_target_group.b
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:targetgroup/tg-bia-b/45e95dfa0ec4c393"
}
import {
  to = aws_lb_listener.http
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:listener/app/bia-alb/0a9353d96dae0a3a/547315a3a4274c53"
}
import {
  to = aws_lb_listener.https
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:listener/app/bia-alb/0a9353d96dae0a3a/d7bd91cc5f200234"
}
# Regra de teste do blue/green (prioridade 1). A regra de produção é a default do listener HTTPS.
import {
  to = aws_lb_listener_rule.test
  id = "arn:aws:elasticloadbalancing:us-east-1:926827998400:listener-rule/app/bia-alb/0a9353d96dae0a3a/d7bd91cc5f200234/dc835fce0d98615c"
}

# --- Security groups
import {
  to = aws_security_group.alb
  id = "sg-0234c760a85142dd5"
}
import {
  to = aws_security_group.ec2
  id = "sg-06555757bc31fc926"
}
# bia-db é compartilhado com a bia-dev: import não altera nada, mas mudanças aqui afetam os labs dela.
import {
  to = aws_security_group.db
  id = "sg-0e29e351da44dc6b3"
}

# --- Regras de SG (11)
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
  to = aws_vpc_security_group_egress_rule.alb_to_ec2
  id = "sgr-0dd83adf242e167be"
}
import {
  to = aws_vpc_security_group_egress_rule.alb_https
  id = "sgr-0a38f4246bb3e476a"
}
import {
  to = aws_vpc_security_group_ingress_rule.ec2_from_alb
  id = "sgr-03cec0cff51fce316"
}
import {
  to = aws_vpc_security_group_egress_rule.ec2_all
  id = "sgr-03a4fc6f0c29cbb05"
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
  to = aws_vpc_security_group_egress_rule.db_all
  id = "sgr-03125bc2156c31b27"
}
