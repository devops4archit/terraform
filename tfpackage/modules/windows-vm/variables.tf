variable "name" {
  description = "Azure and Windows computer name for the VM."
  type        = string

  validation {
    condition     = length(var.name) <= 15 && can(regex("^[A-Za-z0-9-]+$", var.name))
    error_message = "The VM name must be at most 15 characters and contain only letters, numbers, or hyphens."
  }
}

variable "resource_group_name" {
  type = string
}

variable "location" {
  type = string
}

variable "vm_size" {
  description = "Azure VM size. Standard_B2s is a small general-purpose size suitable for a basic Windows lab VM."
  type        = string
  default     = "Standard_B2s"
}

variable "admin_username" {
  type    = string
  default = "azureadmin"
}

variable "admin_password" {
  type      = string
  sensitive = true

  validation {
    condition = length(var.admin_password) >= 12 && length(var.admin_password) <= 123 && (
      (length(regexall("[A-Z]", var.admin_password)) > 0 ? 1 : 0) +
      (length(regexall("[a-z]", var.admin_password)) > 0 ? 1 : 0) +
      (length(regexall("[0-9]", var.admin_password)) > 0 ? 1 : 0) +
      (length(regexall("[^A-Za-z0-9]", var.admin_password)) > 0 ? 1 : 0)
    ) >= 3
    error_message = "The Windows administrator password must be 12-123 characters and include at least three of uppercase, lowercase, numeric, and special characters."
  }
}

variable "vnet_address_space" {
  type    = string
  default = "10.20.0.0/16"
}

variable "subnet_address_prefix" {
  type    = string
  default = "10.20.1.0/24"
}

variable "tags" {
  type    = map(string)
  default = {}
}
