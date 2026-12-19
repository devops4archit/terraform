# Terraform package and Azure remote state

## Create the backend storage

The backend storage must exist before Terraform can use it. First create it with the package's current local state:

```powershell
az login
terraform init
terraform plan
terraform apply
```

Run these commands from `tfpackage`. The Azure identity used by Terraform needs permission to create resource groups, storage accounts, and containers. The AzureRM provider is configured to register core resource providers, including `Microsoft.Storage`. If registration fails for lack of permission, ask a subscription administrator to run:

```powershell
az provider register --namespace Microsoft.Storage --subscription "<subscription-id>"
az provider show --namespace Microsoft.Storage --subscription "<subscription-id>" --query registrationState -o tsv
```

Wait until the registration state is `Registered`, then retry `terraform apply`. The storage account name is derived from the subscription ID by default; if Azure reports that it is already taken, set `backend_storage_account_name` in `terraform.tfvars` to an available 3-24 character lowercase name.

The storage account has HTTPS-only access, blocks public container access, enables blob versioning, and retains deleted blobs for seven days. The account and container will appear in the Azure portal after `terraform apply`.

## Move state to Azure Blob Storage

After the storage resources exist, create `backend.tf` from the example and create a local `backend.hcl` with the values below. Substitute the account name printed by `terraform output -raw backend_storage_account_name`.

```powershell
Copy-Item backend.tf.example backend.tf
```

`backend.hcl`:

```hcl
resource_group_name  = "rg-terraform-state"
storage_account_name = "<storage-account-name-from-terraform-output>"
container_name       = "tfstate"
key                  = "tfpackage.tfstate"
use_azuread_auth     = true
use_cli              = true
```

The signed-in Azure identity must have the **Storage Blob Data Contributor** role on the storage account (or container). Then migrate the existing local state:

```powershell
terraform init -migrate-state -backend-config=backend.hcl
```

Review and confirm Terraform's migration prompt. After migration, Terraform automatically stores state in the configured blob during normal `plan`/`apply` operations; no separate state-file upload is needed. Keep `backend.tf` and the backend settings available for future `terraform init` runs. Do not use `-reconfigure` for this first migration, because it does not migrate local state.

The state-storage resources are managed by this same Terraform state. Keep them intact: deleting the storage account or container would also delete or make the state inaccessible. For production, consider managing backend infrastructure from a separate bootstrap Terraform configuration/state.
