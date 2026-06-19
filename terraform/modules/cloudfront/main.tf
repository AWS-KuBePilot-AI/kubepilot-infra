# ─────────────────────────────────────────────────────────────────────────────
# modules/cloudfront/main.tf
#
# CloudFront distribution for KubePilot AI.
#
# Traffic flow: Route53 → CloudFront → WAF → ALB → EKS Ingress → Services
#
# Two cache behaviours:
#   /api/*  — pass-through, no caching (API responses are dynamic)
#   /*      — cache static assets (HTML, JS, CSS)
#
# Note: This module is created with count = 0 until the ALB DNS name is
# available (Phase 3). Re-apply with enable_cloudfront=true after Phase 3.
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_cloudfront_distribution" "main" {
  enabled             = true
  is_ipv6_enabled     = true
  comment             = "KubePilot AI CDN — ${var.name_prefix}"
  default_root_object = "index.html"
  price_class         = var.price_class

  # WAF protects the distribution at the edge (before requests hit the ALB).
  web_acl_id = var.waf_web_acl_arn

  # Custom domain aliases (empty list when no domain is configured).
  aliases = var.domain_name != "" ? [var.domain_name] : []

  # ── ALB Origin ──────────────────────────────────────────────────────────────
  origin {
    domain_name = var.alb_dns_name
    origin_id   = "alb-origin"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }

    custom_header {
      name  = "X-CloudFront-Secret"
      value = var.name_prefix
    }
  }

  # ── API Cache Behaviour (/api/*) ────────────────────────────────────────────
  # API responses are dynamic — no caching, forward all headers + cookies.
  ordered_cache_behavior {
    path_pattern     = "/api/*"
    target_origin_id = "alb-origin"
    allowed_methods  = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods   = ["GET", "HEAD"]

    forwarded_values {
      query_string = true
      headers      = ["Authorization", "Content-Type", "X-Request-ID"]

      cookies {
        forward = "none"
      }
    }

    min_ttl     = 0
    default_ttl = 0
    max_ttl     = 0

    # Gzip + Brotli compression reduces payload size for JSON responses.
    compress               = true
    viewer_protocol_policy = "redirect-to-https"
  }

  # ── Default Cache Behaviour (/*) ────────────────────────────────────────────
  # Serves the React SPA static assets. Long TTL — assets are hashed by Vite.
  default_cache_behavior {
    target_origin_id = "alb-origin"
    allowed_methods  = ["GET", "HEAD", "OPTIONS"]
    cached_methods   = ["GET", "HEAD"]

    forwarded_values {
      query_string = false

      cookies {
        forward = "none"
      }
    }

    min_ttl     = var.min_ttl
    default_ttl = var.default_ttl
    max_ttl     = var.max_ttl

    compress               = true
    viewer_protocol_policy = "redirect-to-https"
  }

  # ── Viewer Certificate ───────────────────────────────────────────────────────
  dynamic "viewer_certificate" {
    for_each = var.acm_cert_arn != "" ? [1] : []
    content {
      acm_certificate_arn      = var.acm_cert_arn
      ssl_support_method       = "sni-only"
      minimum_protocol_version = "TLSv1.2_2021"
    }
  }

  dynamic "viewer_certificate" {
    for_each = var.acm_cert_arn == "" ? [1] : []
    content {
      cloudfront_default_certificate = true
    }
  }

  # ── Custom Error Pages ───────────────────────────────────────────────────────
  # Return the React app's index.html for 404s so client-side routing works.
  custom_error_response {
    error_code            = 404
    response_code         = 200
    response_page_path    = "/index.html"
    error_caching_min_ttl = 0
  }

  custom_error_response {
    error_code            = 403
    response_code         = 200
    response_page_path    = "/index.html"
    error_caching_min_ttl = 0
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-cloudfront"
  })
}
