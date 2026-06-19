variable "project" {
  description = "Project name (e.g. kubepilot)."
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev or prod)."
  type        = string
}

variable "team" {
  description = "Owning team name applied as a tag."
  type        = string
  default     = "platform"
}

variable "additional_tags" {
  description = "Extra key-value pairs merged into the output tags map."
  type        = map(string)
  default     = {}
}
