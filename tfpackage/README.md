# Terraform package and Azure remote state

Requires Terraform >= 1.7.0.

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

## Windows lab VM

The root configuration calls `modules/windows-vm` to create a Windows Server 2022 VM named `lab1` in `rg-terraform-lab`. It uses `Standard_B2s`, a 64-GB Standard_LRS OS disk, and a private VNet/subnet with no public IP or inbound RDP rule. The VM is private-only; connect through an existing VPN or add a separately secured access path such as Azure Bastion if remote access is needed.

The VM administrator password is required and sensitive. For a local run, set it in the current PowerShell session before planning/applying:

```powershell
$env:TF_VAR_vm_admin_password = '<strong-password>'
terraform plan
terraform apply
```

Do not commit the password or put it in `terraform.tfvars`. Terraform state contains sensitive resource data, so keep the remote state account private and access-controlled.

## GitHub Actions pipeline

The workflow at `.github/workflows/terraform-ci.yml` runs for every push and pull request. It checks Terraform formatting and validity, runs Terraform test cases, scans the Terraform configurations with Checkov (IaC SAST), and runs an OWASP ZAP DAST baseline scan against a temporary OWASP Juice Shop test application. A successful push to `main` automatically applies the saved Terraform plan to Azure; other branches and pull requests never apply infrastructure. The test application is isolated to the DAST job and is not deployed to Azure.

Before enabling automatic deployment:

1. Bootstrap the Azure backend locally and migrate the existing local state using the steps above. Commit `tfpackage/backend.tf` (copied from `backend.tf.example`); the workflow intentionally stops if this file is missing so it never applies with disposable runner-local state.
2. Create an Azure app registration/service principal and add a federated credential with:
   - Issuer: `https://token.actions.githubusercontent.com`
   - Subject: `repo:devops4archit/terraform:environment:production`
   - Audience: `api://AzureADTokenExchange`
3. Grant that identity `Contributor` at the subscription (or appropriate deployment scope), `Storage Blob Data Contributor` on the state storage account, and the permission needed to register `Microsoft.Storage` if it is not already registered.
4. In GitHub, open **Settings > Secrets and variables > Actions > Variables** and add these repository variables:

   | Variable | Value |
   | --- | --- |
   | `AZURE_CLIENT_ID` | App registration / service principal client ID |
   | `AZURE_TENANT_ID` | Microsoft Entra tenant ID |
   | `AZURE_SUBSCRIPTION_ID` | Azure subscription ID |
   | `TF_STATE_RESOURCE_GROUP` | `rg-terraform-state` |
   | `TF_STATE_STORAGE_ACCOUNT` | Value of `terraform output -raw backend_storage_account_name` |
   | `TF_STATE_CONTAINER` | `tfstate` |
   | `TF_STATE_KEY` | `tfpackage.tfstate` |

5. In **Settings > Environments**, configure the `production` environment to allow deployments only from `main`. In **Settings > Secrets and variables > Actions > Secrets**, add `WINDOWS_VM_ADMIN_PASSWORD` with a strong Windows-compatible password. Configure environment protection rules (such as required reviewers) if approval is desired before production applies.

The workflow uses GitHub OIDC; no Azure client secret or GitHub token is stored in the repository. Every push runs the checks and security scans; each successful push to `main` runs `terraform plan` and applies that saved plan automatically. This includes creating the VM and may incur ongoing Azure charges. Protect the `main` branch and review changes before merging, since a merged change can create, modify, or destroy Azure resources.
