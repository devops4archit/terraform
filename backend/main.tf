variable "resource_group_name" {
  type    = string
  default = "rg-terraform-lab"
}
variable "location" {
  type    = string
  default = "centralindia"
}
resource "azurerm_resource_group" "demo" {
  name     = var.resource_group_name
  location = var.location
  tags     = { environment = "lab", managed_by = "terraform" }
}
output "resource_group_id" { value = azurerm_resource_group.demo.id }
