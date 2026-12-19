param(
  [Parameter(Mandatory=$true)][string]$SubscriptionId,
  [string]$Location = 'centralindia',
  [string]$ResourceGroup = 'rg-terraform-lab',
  [string]$ContainerName = 'tfstate',
  [string]$StateKey = 'lab.terraform.tfstate',
  [string]$StorageAccountName = ''
)
$ErrorActionPreference = 'Stop'
function Invoke-AzCli {
  param([string[]]$Arguments)
  & az @Arguments
  if ($LASTEXITCODE -ne 0) { throw "Azure CLI command failed: az $($Arguments -join ' ')" }
}
if (-not (Get-Command az -ErrorAction SilentlyContinue)) { throw 'Azure CLI is required. Install it and run az login.' }
Invoke-AzCli @('account','set','--subscription',$SubscriptionId)
if (-not $StorageAccountName) {
  $suffix = ([guid]::NewGuid().ToString('N')).Substring(0,12)
  $StorageAccountName = "tfstate$suffix"
}
if ($StorageAccountName -notmatch '^[a-z0-9]{3,24}$') { throw 'Storage account name must be 3-24 lowercase letters or digits.' }
Write-Host "Creating/reusing backend resource group: $ResourceGroup"
Invoke-AzCli @('group','create','--name',$ResourceGroup,'--location',$Location,'--output','none')
$exists = & az storage account list --resource-group $ResourceGroup --query "[?name=='$StorageAccountName'].name | [0]" -o tsv
if ($LASTEXITCODE -ne 0) { throw 'Could not check whether the storage account exists.' }
if (-not $exists) {
  Invoke-AzCli @('storage','account','create','--name',$StorageAccountName,'--resource-group',$ResourceGroup,'--location',$Location,'--sku','Standard_LRS','--kind','StorageV2','--min-tls-version','TLS1_2','--allow-blob-public-access','false','--output','none')
}
Invoke-AzCli @('storage','account','blob-service-properties','update','--account-name',$StorageAccountName,'--resource-group',$ResourceGroup,'--enable-versioning','true','--output','none')
$accountId = (& az storage account show --name $StorageAccountName --resource-group $ResourceGroup --query id -o tsv).Trim()
if ($LASTEXITCODE -ne 0) { throw 'Could not determine storage account resource ID.' }
$principalId = (& az ad signed-in-user show --query id -o tsv 2>$null)
if ($LASTEXITCODE -ne 0 -or -not $principalId) { throw 'Cannot determine signed-in user. Assign Storage Blob Data Contributor to your identity, then rerun.' }
$assigned = & az role assignment list --assignee $principalId --scope $accountId --role 'Storage Blob Data Contributor' --query '[0].id' -o tsv
if ($LASTEXITCODE -ne 0) { throw 'Could not check role assignment.' }
if (-not $assigned) {
  Invoke-AzCli @('role','assignment','create','--assignee-object-id',$principalId.Trim(),'--assignee-principal-type','User','--role','Storage Blob Data Contributor','--scope',$accountId,'--output','none')
}
Write-Host 'Creating state container with Entra authentication. RBAC propagation may take several minutes.'
Invoke-AzCli @('storage','container','create','--name',$ContainerName,'--account-name',$StorageAccountName,'--auth-mode','login','--public-access','off','--output','none')
$backend = @"
storage_account_name = "$StorageAccountName"
container_name       = "$ContainerName"
key                  = "$StateKey"
use_azuread_auth     = true
"@
Set-Content -Path (Join-Path $PSScriptRoot 'backend.hcl') -Value $backend -Encoding utf8
Write-Host "Backend ready. Storage account: $StorageAccountName"
Write-Host 'Run: terraform init -backend-config=backend.hcl -reconfigure'
Write-Host 'If migrating an existing local state, use terraform init -backend-config=backend.hcl -migrate-state instead.'
