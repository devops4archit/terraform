mock_provider "azurerm" {}

variables {
  subscription_id   = "00000000-0000-0000-0000-000000000000"
  vm_admin_password = "TestPassw0rd!"
}

run "terraform_state_storage_is_private_and_https_only" {
  command = plan

  assert {
    condition     = azurerm_storage_account.terraform_state.https_traffic_only_enabled
    error_message = "Terraform state storage must require HTTPS."
  }

  assert {
    condition     = azurerm_storage_account.terraform_state.allow_nested_items_to_be_public == false
    error_message = "Terraform state storage must not allow public container access."
  }
}

run "rejects_weak_vm_admin_password" {
  command = plan

  variables {
    vm_admin_password = "weak"
  }

  expect_failures = [var.vm_admin_password]
}
