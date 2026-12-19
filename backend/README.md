# Azure Terraform starter with remote Blob state

## Prerequisites
- Azure CLI, Terraform >= 1.6, PowerShell 7+ (Windows PowerShell 5.1 should also work)
- `az login` and permission to create resource groups/storage accounts and assign RBAC roles (Owner or User Access Administrator / RBAC Administrator plus resource creation rights)
- Azure subscription ID

## First-time setup (VS Code PowerShell terminal)

```powershell
az login
.\bootstrap-backend.ps1 -SubscriptionId '<YOUR_SUBSCRIPTION_ID>'
Copy-Item terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars to insert your subscription ID
terraform init -backend-config=backend.hcl -reconfigure
terraform validate
terraform plan
terraform apply
```

The bootstrap script creates an independent state resource group, Standard_LRS StorageV2 account, and private `tfstate` container; enables blob versioning; assigns the signed-in user Storage Blob Data Contributor; and writes `backend.hcl`.

The state blob is created automatically when Terraform first saves state. The initial Terraform deployment creates only `rg-terraform-lab`.

**Existing local state?** Use `terraform init -backend-config=backend.hcl -migrate-state` rather than `-reconfigure`, and review the migration prompt. Back up state before migration.

**Important:** Role assignments can take several minutes to propagate. If container creation returns 403, wait and rerun with the *same storage account name*, e.g. `-StorageAccountName tfstateabc123...` printed by the script or visible in Azure. Otherwise a new random name will be selected. To avoid this, explicitly supply `-StorageAccountName` from the start.

**Security:** Backend uses Microsoft Entra ID and no stored access key. Restrict storage network access to trusted networks for production; ensure your workstation or pipeline can reach the Blob endpoint. Storage costs and transactions apply. Avoid deleting the backend resource group: it contains your Terraform state. Keep state and backup files confidential.

**CI/CD:** Use workload identity federation/OIDC and grant the pipeline identity Storage Blob Data Contributor on the backend container. Grant separate infrastructure permissions as needed.

**Note:** This package has not been executed against your Azure subscription.
