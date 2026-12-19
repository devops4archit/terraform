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
