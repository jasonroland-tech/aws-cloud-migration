# Part 4: after cutover, make the migrated portal highly available.
# A golden image of the migrated server runs as at least two copies, in different
# availability zones, behind an Application Load Balancer. Auto Scaling replaces a copy
# that fails and adds copies when CPU stays high.
# Nothing here is created until you set golden_ami_id (see LAB-GUIDE Part 4).

variable "golden_ami_id" {
  description = "AMI made from the migrated server after cutover. Leave empty until Part 4."
  type        = string
  default     = ""
}

variable "instance_type" {
  description = "Size for each copy of the portal."
  type        = string
  default     = "t3.micro"
}

variable "dns" {
  description = "Optional: a Route 53 hosted zone you own and a record name, to point DNS at the load balancer."
  type = object({
    zone_id = string
    name    = string
  })
  default = null
}

locals {
  scale = var.golden_ami_id == "" ? 0 : 1
}

# The default VPC has one public subnet per availability zone, so this spreads across buildings.
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

# ---------- Security groups: the internet reaches only the load balancer ----------
resource "aws_security_group" "alb" {
  count       = local.scale
  name        = "lakeview-portal-alb"
  description = "HTTP from the tester to the load balancer"
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_vpc_security_group_ingress_rule" "alb_http_from_me" {
  count             = local.scale
  security_group_id = aws_security_group.alb[0].id
  cidr_ipv4         = "${var.my_ip}/32"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "alb_to_portal" {
  count                        = local.scale
  security_group_id            = aws_security_group.alb[0].id
  referenced_security_group_id = aws_security_group.portal[0].id
  from_port                    = 80
  to_port                      = 80
  ip_protocol                  = "tcp"
}

# The copies accept web traffic only from the load balancer, never directly from the internet.
resource "aws_security_group" "portal" {
  count       = local.scale
  name        = "lakeview-portal-copies"
  description = "HTTP only from the load balancer"
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_vpc_security_group_ingress_rule" "portal_from_alb" {
  count                        = local.scale
  security_group_id            = aws_security_group.portal[0].id
  referenced_security_group_id = aws_security_group.alb[0].id
  from_port                    = 80
  to_port                      = 80
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "portal_all" {
  count             = local.scale
  security_group_id = aws_security_group.portal[0].id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ---------- Load balancer ----------
resource "aws_lb" "portal" {
  count              = local.scale
  name               = "lakeview-portal"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb[0].id]
  subnets            = data.aws_subnets.default.ids
}

resource "aws_lb_target_group" "portal" {
  count                = local.scale
  name                 = "lakeview-portal"
  port                 = 80
  protocol             = "HTTP"
  vpc_id               = data.aws_vpc.default.id
  deregistration_delay = 30

  health_check {
    path                = "/"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    interval            = 15
  }
}

resource "aws_lb_listener" "http" {
  count             = local.scale
  load_balancer_arn = aws_lb.portal[0].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.portal[0].arn
  }
}

# ---------- Copies of the migrated server ----------
resource "aws_launch_template" "portal" {
  count                  = local.scale
  name                   = "lakeview-portal"
  image_id               = var.golden_ami_id
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.portal[0].id]

  iam_instance_profile {
    name = aws_iam_instance_profile.migrated.name
  }

  # IMDSv2 only: blocks the metadata credential theft trick used in SSRF attacks.
  metadata_options {
    http_tokens = "required"
  }

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "lakeview-portal" }
  }
}

resource "aws_autoscaling_group" "portal" {
  count                     = local.scale
  name                      = "lakeview-portal"
  min_size                  = 2
  max_size                  = 4
  desired_capacity          = 2
  vpc_zone_identifier       = data.aws_subnets.default.ids
  target_group_arns         = [aws_lb_target_group.portal[0].arn]
  health_check_type         = "ELB" # replace a copy the load balancer says is unhealthy, not only a dead VM
  health_check_grace_period = 120

  launch_template {
    id      = aws_launch_template.portal[0].id
    version = "$Latest"
  }
}

# Add copies when average CPU stays above 50%, remove them when it drops.
resource "aws_autoscaling_policy" "cpu" {
  count                  = local.scale
  name                   = "lakeview-portal-cpu-50"
  autoscaling_group_name = aws_autoscaling_group.portal[0].name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 50
  }
}

# ---------- Optional DNS: point the name at the load balancer, never at one server ----------
resource "aws_route53_record" "portal" {
  count   = local.scale == 1 && var.dns != null ? 1 : 0
  zone_id = var.dns.zone_id
  name    = var.dns.name
  type    = "A"

  alias {
    name                   = aws_lb.portal[0].dns_name
    zone_id                = aws_lb.portal[0].zone_id
    evaluate_target_health = true
  }
}

output "portal_url" {
  description = "The load balancer's address. Use this instead of any one server's IP."
  value       = local.scale == 1 ? "http://${aws_lb.portal[0].dns_name}" : null
}
