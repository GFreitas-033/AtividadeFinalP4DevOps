terraform {
  required_version = ">= 1.6"
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.0"
    }
  }
}

provider "cloudflare" {}

resource "cloudflare_pages_project" "site" {
  name              = var.project_name
  account_id        = var.account_id
  production_branch = var.production_branch
}
