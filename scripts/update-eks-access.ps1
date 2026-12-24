$ErrorActionPreference = "Stop"

$REGION = "ap-south-1"
$AWS_PROFILE = "devops-new"
$CLUSTER_NAME = "eks-gitops-dev"

$PROJECT_ROOT = Split-Path -Parent $PSScriptRoot
$TERRAFORM_DIR = Join-Path $PROJECT_ROOT "terraform"
$TFVARS_FILE = Join-Path $TERRAFORM_DIR "terraform.tfvars"

Write-Host "Starting EKS access verification...." -ForegroundColor Cyan

# Validate required tools

$REQUIRED_TOOLS = @("aws", "terraform", "kubectl")

foreach($TOOL in $REQUIRED_TOOLS) {
    if (-not(Get-Command $TOOL -ErrorAction SilentlyContinue)) {
        throw "Required tool not found: $TOOL"
    }
}

#validate Terraform variables files

if(-not(Test-Path -LiteralPath $TFVARS_FILE -PathType Leaf)) {
    throw "Terraform variables file not found: $TFVARS_FILE"
}

Write-Host "Prerequisite validation successful." -ForegroundColor Green

# Validate AWS account identity

$EXPECTED_ACCOUNT_ID = "985416473883"

$CURRENT_ACCOUNT_ID = aws sts get-caller-identity `
    --profile $AWS_PROFILE `
    --region $REGION `
    --query Account `
    --output text `
    --no-cli-pager

if ($LASTEXITCODE -ne 0) {
    throw "Failed to verify AWS account identity."
}

if ($CURRENT_ACCOUNT_ID -ne $EXPECTED_ACCOUNT_ID) {
    throw "Unexpected AWS account. Execution stopped."
}

Write-Host "AWS account verification successful." -ForegroundColor Green

# Detect current public IP

$CURRENT_IP = (Invoke-RestMethod `
    -Uri "https://checkip.amazonaws.com" `
    -TimeoutSec 15).Trim()

$PARSED_IP = $null

if (-not[System.Net.IPAddress]::tryParse($CURRENT_IP,[ref]$PARSED_IP)) {
    throw "Invalid public addredd detected."
}

if ($PARSED_IP.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork) {
    throw "EXPECTED an IPv4 address."
}

$CURRENT_CIDR = "$CURRENT_IP/32"

Write-Host "Current public CIDR: $CURRENT_CIDR" -ForegroundColor Cyan

# Retrieve EKS cluster configuration

$CLUSTER_JSON = aws eks describe-cluster `
    --name $CLUSTER_NAME `
    --region $REGION `
    --profile $AWS_PROFILE `
    --output json `
    --no-cli-pager

if ($LASTEXITCODE -ne 0) {
    throw "Failed to retrieve EKS cluster configuration"
}

$CLUSTER = ($CLUSTER_JSON | ConvertFrom-Json).cluster

if ($CLUSTER.status -ne "ACTIVE") {
    throw "EKS cluster is not active."
}

$ALLOWED_CIDRS = @($CLUSTER.resourcesVpcConfig.publicAccessCidrs)

Write-Host "Cluster status: $($CLUSTER.status)" -ForegroundColor Green
Write-Host " Allowed CIDRs: $($ALLOWED_CIDRS -join ', ')"


# Compare current and allowed CIDRs

if ($ALLOWED_CIDRS.Count -ne 1) {
    throw "Expected exactly one allowed CIDR. Manual review required."
}

if ($ALLOWED_CIDRS[0] -eq $CURRENT_CIDR) {
    Write-Host "Public IP is already allowed." -ForegroundColor Green
    Write-Host "No infrastructure update required."
}
else {

Write-Host "Public IP mismatch detected." -ForegroundColor Yellow
Write-Host "Exixting CIDR: $($ALLOWED_CIDRS[0])"
Write-Host "Required CIDR: $CURRENT_CIDR"

# Update Terraform variables

$CONTENT = Get-Content -LiteralPath $TFVARS_FILE -Raw

$PATTERN = '(?m)^[ \t]*allowed_public_cidrs[ \t]*=[ \t]*\[[^\]\r\n]*\]'

$MATCHES_FOUND = [regex]::Matches($CONTENT,$PATTERN)

if ($MATCHES_FOUND.Count -ne 1) {
    throw "Expected exactly one single-line allowed_public_cidrs variable."
}

$NEW_VALUE = 'allowed_public_cidrs = ["' +$CURRENT_CIDR + '"]'

$UPDATED_CONTENT = [regex]::Replace(
    $CONTENT,
    $PATTERN,
    $NEW_VALUE
)

Write-Host "Terraform variable prepared successfully." -ForegroundColor Green

$PLAN_FILE = Join-Path $TERRAFORM_DIR "eks-access-update.tfplan"

[System.IO.File]::WriteAllText($TFVARS_FILE, $UPDATED_CONTENT)

#Generate Terraform plan

terraform "-chdir=$TERRAFORM_DIR" plan `
    "-out=$PLAN_FILE"

if ($LASTEXITCODE -ne 0) {
    [System.IO.File]::WriteAllText($TFVARS_FILE,$CONTENT)
    throw "Terraform plan failed. Original configuration restored."
}


# Validate Terraform plan

$PLAN_JSON = terraform "-chdir=$TERRAFORM_DIR" show `
    -json "$PLAN_FILE"

if ($LASTEXITCODE -ne 0) {
    [System.IO.File]::WriteAllText($TFVARS_FILE, $CONTENT)
    Remove-Item -LiteralPath $PLAN_FILE
    throw "Failed to inspect Terraform plan."
}

$PLAN = $PLAN_JSON | ConvertFrom-Json

$CHANGES = @($PLAN.resource_changes | Where-Object {
    $_.mode -eq "managed" -and
    ($_.change.actions -join ",") -ne "no-op"
})

if ($CHANGES.Count -ne 1 -or
    $CHANGES[0].address -ne "aws_eks_cluster.main" -or
    ($CHANGES[0].change.actions -join ",") -ne "update") {

    [System.IO.File]::WriteAllText($TFVARS_FILE, $CONTENT)
    Remove-Item -LiteralPath $PLAN_FILE
    throw "Unexpected infrastructure changes detected."
}

Write-Host "Terraform plan safety check passed." -ForegroundColor Green


#Request user approval

$APPROVAL = Read-Host "Review the plan. Type yes to apply"

if ($APPROVAL -cne "yes") {
    [System.IO.File]::WriteAllText($TFVARS_FILE, $CONTENT)
    Remove-Item -LiteralPath $PLAN_FILE
    Write-Host "Update cancelled. Original configuration restored."
    return
}

#Apply approved Terraform plan

Write-Host "Applying approved Terraform plan..." -ForegroundColor Cyan

terraform "-chdir=$TERRAFORM_DIR" apply `
    "$PLAN_FILE"

$APPLY_EXIT_CODE = $LASTEXITCODE

Remove-Item -LiteralPath $PLAN_FILE -ErrorAction SilentlyContinue

if ($APPLY_EXIT_CODE -ne 0) {
    throw "Terraform apply failed. Review AWS and Terraform state before retrying."
}

Write-Host "EKS access configuration update successfully." -ForegroundColor Green
}

#Verify Kubernetes connectivity

Write-Host "Verifying kubernetes connectivity..." -ForegroundColor Cyan

aws eks update-kubeconfig `
    --name $CLUSTER_NAME `
    --region $REGION `
    --profile $AWS_PROFILE `
    --alias eks-gitops-dev-mumbai

if ($LASTEXITCODE -ne 0) {
    throw "Failed to update kubeconfig."
}

kubectl get nodes `
    --request-timeout=30s

if ($LASTEXITCODE -ne 0) {
    throw "Kubernetes connectivity verification failed."
}


kubectl get pods `
    --namespace eks-gitops-dev `
    --request-timeout=30s

if ($LASTEXITCODE -ne 0) {
    throw "Failed to retrieve application pods."
}

Write-Host "EKS access verification complated successfully." -ForegroundColor Green
