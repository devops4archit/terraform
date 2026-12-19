resource "azurerm_resource_group" "demo" {
  name     = var.resource_group_name
  location = var.location
  tags = {
    environment = "lab"
    managed_by  = "terraform"
  }
}

resource "azurerm_resource_group" "terraform_state" {
  name     = "rg-terraform-state"
  location = var.location
  tags = {
    environment = "lab"
    managed_by  = "terraform"
    purpose     = "terraform-state"
  }
}

resource "azurerm_storage_account" "terraform_state" {
  name                     = local.backend_storage_account_name
  resource_group_name      = azurerm_resource_group.terraform_state.name
  location                 = azurerm_resource_group.terraform_state.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 7
    }
  }

  tags = {
    environment = "lab"
    managed_by  = "terraform"
    purpose     = "terraform-state"
  }
}

resource "azurerm_storage_container" "terraform_state" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.terraform_state.id
  container_access_type = "private"
}

module "lab1" {
  source              = "./modules/windows-vm"
  name                = "lab1"
  resource_group_name = azurerm_resource_group.demo.name
  location            = var.location
  admin_username      = var.vm_admin_username
  admin_password      = var.vm_admin_password
  tags = {
    environment = "lab"
    managed_by  = "terraform"
  }
}

variable "resource_group_name" {
  type    = string
  default = "rg-terraform-lab"
}

variable "location" {
  type    = string
  default = "centralindia"
}

variable "backend_storage_account_name" {
  description = "Optional globally unique Azure Storage account name for Terraform state. Leave empty to derive one from the subscription ID."
  type        = string
  default     = ""

  validation {
    condition     = var.backend_storage_account_name == "" || can(regex("^[a-z0-9]{3,24}$", var.backend_storage_account_name))
    error_message = "The backend storage account name must be 3-24 lowercase letters or digits."
  }
}

variable "vm_admin_username" {
  description = "Local administrator username for the lab1 Windows VM."
  type        = string
  default     = "azureadmin"
}

variable "vm_admin_password" {
  description = "Local administrator password for the lab1 Windows VM. Supply it through TF_VAR_vm_admin_password or a secret store."
  type        = string
  sensitive   = true

  validation {
    condition = length(var.vm_admin_password) >= 12 && length(var.vm_admin_password) <= 123 && (
      (length(regexall("[A-Z]", var.vm_admin_password)) > 0 ? 1 : 0) +
      (length(regexall("[a-z]", var.vm_admin_password)) > 0 ? 1 : 0) +
      (length(regexall("[0-9]", var.vm_admin_password)) > 0 ? 1 : 0) +
      (length(regexall("[^A-Za-z0-9]", var.vm_admin_password)) > 0 ? 1 : 0)
    ) >= 3
    error_message = "The Windows administrator password must be 12-123 characters and include at least three of uppercase, lowercase, numeric, and special characters."
  }
}

locals {
  backend_storage_account_name = var.backend_storage_account_name != "" ? var.backend_storage_account_name : "tfstate${substr(sha256(var.subscription_id), 0, 16)}"
}

output "resource_group_id" {
  value = azurerm_resource_group.demo.id
}

output "backend_resource_group_name" {
  value = azurerm_resource_group.terraform_state.name
}

output "backend_storage_account_name" {
  value = azurerm_storage_account.terraform_state.name
}

output "backend_container_name" {
  value = azurerm_storage_container.terraform_state.name
}

output "lab1_private_ip_address" {
  value = module.lab1.private_ip_address
}

output "lab1_vm_id" {
  value = module.lab1.vm_id
}
