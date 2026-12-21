# ArgoCD and GitOps Implementation

## 1. Overview

This phase implements automated GitOps-based continuous delivery for a containerized Flask application running on Amazon EKS.

ArgoCD continuously reconciles the Kubernetes cluster with the desired application configuration stored in GitHub.

The implementation demonstrates:

- Declarative application deployment
- Automated continuous delivery
- Git-based configuration management
- Configuration drift correction
- Automated self-healing
- Git-based application rollback
- Container image traceability
- Restricted application deployment permissions

## 2. GitOps Architecture

```text
Developer
    |
    v
GitHub Repository
    |
    v
GitHub Actions
    |
    +-- Application Unit Tests
    |
    +-- Docker Image Build
    |
    +-- Trivy Vulnerability Scan
    |
    +-- Container Smoke Test
    |
    +-- AWS OIDC Authentication
    |
    +-- Amazon ECR Image Publishing
    |
    +-- Automated GitOps Configuration Update
    |
    v
GitHub Repository - Desired State
    |
    v
ArgoCD
    |
    v
Amazon EKS
    |
    +-- Kubernetes Deployment
    +-- Kubernetes Service
    +-- Kubernetes ConfigMap
    |
    v
Application Pods
```

GitHub Actions handles continuous integration and image publishing, while ArgoCD handles continuous delivery.

The CI pipeline does not require direct Kubernetes cluster access.

## 3. Technology Stack

| Technology | Purpose |
|---|---|
| Amazon EKS | Managed Kubernetes platform |
| Amazon ECR | Container image registry |
| Terraform | Infrastructure provisioning |
| GitHub Actions | Continuous integration |
| ArgoCD | GitOps continuous delivery |
| Helm | Kubernetes manifest templating |
| Docker | Application containerization |
| Trivy | Container vulnerability scanning |
| AWS IAM OIDC | Temporary CI authentication |
| Python Flask | Application framework |
| Gunicorn | Application server |

## 4. Repository Structure

```text
aws-eks-gitops-platform/
├── .github/
│   └── workflows/
│       └── ci.yaml
├── app/
├── argocd/
│   ├── values.yaml
│   ├── applications/
│   │   └── eks-gitops-dev.yaml
│   └── projects/
│       └── eks-gitops-project.yaml
├── gitops/
│   └── environments/
│       └── dev/
│           └── values.yaml
├── helm/
│   └── eks-gitops-app/
├── kubernetes/
├── scripts/
├── terraform/
└── docs/
```

The Helm chart defines reusable Kubernetes templates.

The GitOps environment values file defines the desired application configuration for the development environment.

ArgoCD uses these files to generate and deploy Kubernetes manifests.

## 5. ArgoCD Installation

ArgoCD was installed on Amazon EKS using the official Argo Helm chart.

| Configuration | Value |
|---|---|
| Namespace | argocd |
| Helm release | argocd |
| Helm chart version | 10.20.12 |
| ArgoCD version | v3.6.6 |
| Server service type | ClusterIP |
| TLS | Enabled |
| Deployment model | Non-HA |
| Public ingress | Disabled |

Installation commands:

```powershell
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update
```

```powershell
helm upgrade --install argocd argo/argo-cd `
    --namespace argocd `
    --create-namespace `
    --version 10.20.12 `
    --values .\argocd\values.yaml `
    --wait `
    --wait-for-jobs `
    --timeout 10m
```

Custom resource requests and limits were configured to control resource consumption within the development cluster.

## 6. ArgoCD Components

| Component | Responsibility |
|---|---|
| API Server | UI, API and authentication |
| Repository Server | Git repository access and manifest generation |
| Application Controller | Desired and actual state reconciliation |
| Redis | Internal caching |
| ApplicationSet Controller | Application generation and management |

The installation uses a lightweight, non-HA configuration suitable for a development and portfolio environment.

## 7. ArgoCD Access and Security

The ArgoCD server is exposed internally through a ClusterIP service.

Local administrative access is provided using Kubernetes port forwarding.

```powershell
kubectl port-forward `
    --namespace argocd `
    --address 127.0.0.1 `
    service/argocd-server `
    8080:443
```

Security controls implemented:

- No public ArgoCD load balancer
- Loopback-only administrative port forwarding
- TLS-enabled ArgoCD server
- Initial administrator password rotation
- Initial administrator secret removal
- Restricted AppProject configuration
- Explicit application destination restrictions

The built-in administrator account remains enabled for development administration.

Passwords and authentication tokens are not stored in the Git repository.

## 8. AppProject Configuration

The custom AppProject is named `eks-gitops-project`.

Configuration file:

`argocd/projects/eks-gitops-project.yaml`

The project restricts:

- Allowed Git source repositories
- Allowed Kubernetes destination cluster
- Allowed application namespace
- Allowed namespace-scoped resource types
- Application-managed cluster-scoped resources

Allowed application resource types:

| API Group | Resource |
|---|---|
| Core | ConfigMap |
| Core | Service |
| apps | Deployment |

Orphaned resource warnings are enabled.

The AppProject reduces the deployment scope of applications associated with it.

## 9. ArgoCD Application Configuration

Application name: `eks-gitops-app`

Configuration file:

`argocd/applications/eks-gitops-dev.yaml`

| Parameter | Value |
|---|---|
| AppProject | eks-gitops-project |
| Target revision | main |
| Helm chart path | helm/eks-gitops-app |
| Helm release name | eks-gitops-app |
| Destination namespace | eks-gitops-dev |
| Revision history limit | 5 |

The environment-specific values file is referenced through:

```yaml
helm:
  releaseName: eks-gitops-app
  valueFiles:
    - ../../gitops/environments/dev/values.yaml
```

This separates reusable application templates from environment-specific deployment configuration.

## 10. Helm to ArgoCD Migration

The application was initially deployed using Kubernetes manifests and subsequently managed using Helm.

The existing Helm-managed resources were migrated to ArgoCD management.

Migration procedure:

1. Verify existing Helm release and Kubernetes resources.
2. Create matching GitOps environment values.
3. Render and validate Helm manifests.
4. Create the restricted AppProject.
5. Create the ArgoCD Application.
6. Review desired and actual state differences.
7. Perform the initial synchronization.
8. Verify application resource tracking.
9. Validate application endpoints.

Migration results:

- Existing Deployment, Service and ConfigMap were adopted.
- Existing application Pod UIDs remained unchanged.
- Kubernetes Service ClusterIP remained unchanged.
- Application endpoints responded successfully.
- ArgoCD reported Synced and Healthy.

No Pod recreation was observed during the initial migration.

Continuous traffic testing was not performed, so zero downtime was not independently established.

The previous Helm release history is retained, but direct Helm upgrades and rollbacks must not be used for application management after GitOps adoption.

## 11. Automated Synchronization

The following synchronization policy was configured:

```yaml
syncPolicy:
  automated:
    enabled: true
    prune: false
    selfHeal: true
    allowEmpty: false
```

| Setting | Purpose |
|---|---|
| enabled | Automatically synchronize Git changes |
| selfHeal | Correct detected live configuration drift |
| prune | Automatically remove obsolete managed resources |
| allowEmpty | Permit synchronization to an empty desired state |

Automatic pruning is intentionally disabled to reduce accidental resource deletion risk during development.

## 12. CI/CD and GitOps Integration

The GitHub Actions pipeline performs the following stages:

1. Application unit testing.
2. Docker image building.
3. Container vulnerability scanning.
4. HIGH and CRITICAL vulnerability quality gate.
5. Container smoke testing.
6. AWS authentication using OIDC.
7. Immutable container image publishing to Amazon ECR.
8. Published image verification.
9. GitOps environment values update.
10. Helm configuration validation.
11. Automated Git commit and push.

ArgoCD detects the updated Git configuration and automatically deploys the application.

The GitOps update job uses the source commit SHA as the container image tag.

The workflow also verifies that the source revision has not become stale before updating the GitOps configuration.

No permanent AWS access keys are required by the CI pipeline.

## 13. Container Image Traceability

Container images are tagged using the full Git source commit SHA.

Validated source revision:

```text
43b7562667214fe5d4d603d94897dd3d17014a2b
```

Validated ECR image digest:

```text
sha256:bf2727d47133d4e347a714731b76cd0c8ee5a2270128677bf8216db1e56f064b
```

The published ECR digest was compared with the running Kubernetes container image IDs.

Both application Pods reported the matching digest during the initial automated deployment validation.

The application version endpoint also returned the expected source commit SHA.

This provides traceability between:

```text
Source Commit
    |
    v
Container Image Tag
    |
    v
ECR Image Digest
    |
    v
GitOps Configuration
    |
    v
Running Application
```

The deployment currently uses immutable image tags. Direct digest-pinned deployment is a future improvement.

## 14. Automated Self-Healing Test

Objective:

Verify that ArgoCD automatically corrects configuration drift.

Git desired state:

```yaml
replicaCount: 2
```

A manual scaling operation was performed:

```powershell
kubectl scale deployment eks-gitops-app `
    --namespace eks-gitops-dev `
    --replicas=3
```

ArgoCD automatically restored the Deployment to two replicas.

Validation results:

| Test | Result |
|---|---|
| Manual scaling operation | Successful |
| Desired replica count restoration | Successful |
| Final ready replicas | 2 |
| ArgoCD synchronization | Synced |
| Application health | Healthy |
| Synchronization initiator | Automated |
| Operation status | Succeeded |

No manual synchronization was required.

The exact self-healing recovery duration was not recorded.

## 15. GitOps Rollback Testing

Objective:

Restore a previous stable application version using Git without directly modifying Kubernetes resources.

Initial stable version:

```text
1.0.3
```

Automated GitOps deployment commit:

```text
837a0976f76223a07851c16db2c458ef5b30fb28
```

Rollback command:

```powershell
git revert --no-edit 837a097
git push origin main
```

Rollback commit:

```text
d26b847b7933d257e9e71f5972656799b17e56d7
```

ArgoCD detected the rollback commit and automatically restored application version `1.0.3`.

Validation results:

| Test | Result |
|---|---|
| Previous image available in ECR | Passed |
| Git revert operation | Passed |
| Automated synchronization | Passed |
| Kubernetes rolling update | Passed |
| Previous image deployment | Passed |
| Application version verification | Passed |
| Health endpoint | Healthy |
| Readiness endpoint | Ready |

The rollback reused an existing container image without rebuilding the application.

## 16. Latest Version Restoration

After successful rollback validation, the rollback commit was reverted.

```powershell
git revert --no-edit
