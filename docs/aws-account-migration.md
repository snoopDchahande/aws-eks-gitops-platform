# AWS Account and Region Migration

## 1. Overview

The AWS EKS GitOps Platform was migrated from the Sydney region (`ap-southeast-2`) to a new AWS account in the Mumbai region (`ap-south-1`) following the expiration of the previous AWS Free Plan.

**Migration date:** 23–24 December 2026

The objective was to recreate the infrastructure, restore automated application delivery, and validate existing security controls without reusing the previous account's Terraform state.

## 2. Migration Strategy

- Backed up the previous Terraform state, configuration and execution plans.
- Archived the old state separately from the active Terraform workspace.
- Configured a dedicated AWS CLI profile for the new account.
- Implemented AWS account validation in the Terraform provider.
- Updated regional configuration and availability zones.
- Provisioned fresh infrastructure using Terraform.
- Updated GitHub Actions repository variables and OIDC authentication.
- Rebuilt and published the application container image.
- Reinstalled ArgoCD and restored GitOps-based deployment.
- Validated application functionality and runtime security.

## 3. Infrastructure Configuration

| Component | Configuration |
|---|---|
| AWS Region | ap-south-1 |
| EKS Cluster | eks-gitops-dev |
| Kubernetes Version | 1.37 |
| VPC CIDR | 10.0.0.0/16 |
| Availability Zones | 2 |
| Public Subnets | 2 |
| Private Subnets | 2 |
| NAT Gateway | 1 |
| Worker Nodes | 2 |
| Instance Type | c7i-flex.large |
| Container Registry | Amazon ECR |
| Infrastructure Management | Terraform |
| Terraform Resources Provisioned | 37 |

Worker nodes operate in private subnets. Public Kubernetes API access is restricted to an approved public IP address.

## 4. Managed EKS Add-ons

| Add-on | Version | Status |
|---|---|---|
| VPC CNI | v1.23.3-eksbuild.2 | ACTIVE |
| CoreDNS | v1.14.7-eksbuild.35 | ACTIVE |
| kube-proxy | v1.37.0-eksbuild.39 | ACTIVE |
| EKS Pod Identity Agent | v1.4.1-eksbuild.3 | ACTIVE |

## 5. CI/CD Pipeline Restoration

The GitHub Actions pipeline was successfully restored using AWS OIDC authentication without permanent AWS access keys.

The pipeline includes:

1. Application unit testing.
2. Docker image building.
3. Trivy vulnerability scanning and security gating.
4. Container image publishing to Amazon ECR.
5. Automated GitOps configuration updates.

**Validation evidence:**

- GitHub Actions run: 51428622038
- Application source commit: 2e6aa6c
- Automated GitOps commit: 864b36f
- Pipeline jobs: 5/5 successful

The deployed container image uses an immutable Git commit SHA tag. The running application image digest was verified against Amazon ECR.

## 6. ArgoCD Restoration

ArgoCD was installed using Helm.

| Parameter | Configuration |
|---|---|
| Helm Chart Version | 10.20.12 |
| ArgoCD Version | 3.6.6 |
| Namespace | argocd |
| Application | eks-gitops-app |
| Application Namespace | eks-gitops-dev |
| Automated Synchronization | Enabled |
| Self-Healing | Enabled |
| Automated Pruning | Disabled |
| Synchronization Status | Synced |
| Health Status | Healthy |

ArgoCD successfully deployed the application from the GitOps repository without requiring a manual application deployment.

## 7. Application Validation

Two application replicas were successfully deployed.

| Endpoint | Result |
|---|---|
| / | Application response received |
| /health | healthy |
| /ready | ready |

Endpoint testing was performed through Kubernetes service port-forwarding.

Both application replicas were running and ready with zero reported restarts during verification.

## 8. Runtime Security Validation

Security controls were individually tested on both application replicas.

| Security Control | Result |
|---|---|
| Non-root execution | Passed |
| User ID and Group ID 10001 | Passed |
| Read-only root filesystem | Passed |
| Writable temporary directory | Passed |
| Service account token disabled | Passed |
| Linux capabilities dropped | Passed |
| Privilege escalation disabled | Passed |
| Seccomp filtering | Passed |
| RuntimeDefault Seccomp configuration | Verified |

Runtime verification confirmed that all five Linux capability sets were zero, NoNewPrivs was enabled, and Seccomp filtering was active.

## 9. Incident and Recovery: Kubernetes API Connectivity

### Incident

Following a change in the workstation's public IP address, kubectl commands failed with API server connection timeouts.

### Root Cause

The EKS public API endpoint was restricted to the previously approved public IP address.

### Resolution

The existing PowerShell automation script was executed to:

1. Detect the current public IP.
2. Validate the AWS account.
3. Compare the current IP with the EKS allowed CIDR.
4. Update Terraform variables.
5. Generate and validate a Terraform execution plan.
6. Request manual approval.
7. Apply the approved configuration change.
8. Verify Kubernetes connectivity.

### Recovery Results

- Resources added: 0
- Resources changed: 1
- Resources destroyed: 0
- Terraform apply duration: 1 minute 14 seconds
- Worker nodes: 2/2 Ready
- Application replicas: 2/2 Running

The incident was resolved without recreating the cluster or replacing application workloads.

## 10. Security and Operational Improvements

- Terraform AWS account validation.
- GitHub Actions AWS account validation.
- Restricted Kubernetes API endpoint access.
- Immutable container image tags.
- OIDC-based temporary AWS credentials.
- Automated public IP access recovery.
- Runtime container security verification.

## 11. Known Limitations and Pending Improvements

- Previous AWS account resource cleanup could not be verified.
- Terraform state remains locally managed.
- The environment uses a single NAT gateway.
- ArgoCD is configured as a non-HA development installation.
- VPC CNI Pod Identity association is pending.
- The worker node IAM role temporarily retains the VPC CNI policy.
- Network policies, autoscaling and disruption budgets remain pending.
- Application endpoint tests do not establish load-balancing behavior across replicas.
- The kubeconfig alias improvement requires runtime validation.
- Standalone Kubernetes manifests are retained as reference material; Helm and ArgoCD are the authoritative deployment mechanism.

## 12. Conclusion

The migration successfully restored the AWS infrastructure, secure CI/CD pipeline, GitOps deployment and application runtime security controls.

The platform is operational in the Mumbai region and ready for the remaining IAM least-privilege, network security, scalability and resilience improvements.
