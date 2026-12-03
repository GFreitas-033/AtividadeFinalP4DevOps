variable "account_id" {
  description = "Cloudflare Account ID (passado via TF_VAR_account_id no Jenkins, nunca versionado com segredo)"
  type        = string
}

variable "project_name" {
  description = "Nome exato do projeto Cloudflare Pages ja existente"
  type        = string
  default     = "unisin-site"
}

variable "production_branch" {
  description = "Branch de producao do Pages"
  type        = string
  default     = "main"
}
