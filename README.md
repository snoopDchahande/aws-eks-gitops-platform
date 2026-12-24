# Production-Grade AWS EKS + GitOps Platform
# Production-Grade AWS EKS + GitOps Platform

![AWS](https://img.shields.io/badge/AWS-EKS-FF9900?logo=amazonwebservices&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-1.37-326CE5?logo=kubernetes&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-IaC-844FBA?logo=terraform&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Containerization-2496ED?logo=docker&logoColor=white)
![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-CI/CD-2088FF?logo=githubactions&logoColor=white)
![ArgoCD](https://img.shields.io/badge/ArgoCD-GitOps-EF7B4D?logo=argo&logoColor=white)
![Helm](https://img.shields.io/badge/Helm-Kubernetes-0F1689?logo=helm&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white)
![Trivy](https://img.shields.io/badge/Trivy-Security-1904DA)

## Project Overview

An end-to-end, production-oriented DevOps platform built on AWS Elastic Kubernetes Service (EKS), implementing automated infrastructure provisioning, secure container delivery, GitOps-based deployments, Kubernetes security hardening, horizontal autoscaling, and controlled failure recovery.

The project demonstrates how modern cloud-native applications can be built, tested, secured, deployed, and operated using declarative infrastructure and automated delivery workflows.

This is a hands-on engineering portfolio project deployed and functionally validated in an AWS development environment.

## Key Engineering Outcomes

- Provisioned AWS infrastructure using reusable Terraform configurations.
- Deployed a managed EKS cluster with private worker nodes across two Availability Zones.
- Implemented an automated CI pipeline with unit tests, container builds, vulnerability scanning, and smoke tests.
- Eliminated the need for long-lived AWS access keys in GitHub Actions through OIDC authentication.
- Automated application deployment using Helm and ArgoCD.
- Implemented container runtime hardening and Kubernetes network isolation.
- Validated horizontal autoscaling from two to five application replicas and back to two.
- Tested Pod Disruption Budget enforcement.
- Demonstrated Kubernetes pod replacement and container restart recovery.
- Validated ArgoCD configuration drift detection and automatic self-healing.
- Simulated a failed image deployment and recovered through Git-based rollback.
- Implemented safer ECR image retention to preserve tagged rollback candidates.

## Architecture

```mermaid
flowchart TD
    DEV["Developer"] --> GH["GitHub Repository"]

    subgraph CI["GitHub Actions CI/CD"]
        TEST["Python Unit Tests"]
        BUILD["Docker Build"]
        SCAN["Trivy Vulnerability Scan"]
        GATE{"Security Gate"}
        FAIL["Pipeline Blocked"]
        SMOKE["Container Smoke Tests"]
        OIDC["AWS OIDC Authentication"]
        PUBLISH["Publish Image"]
        UPDATE["Update GitOps Values"]

        TEST --> BUILD --> SCAN --> GATE
        GATE -->|Fail| FAIL
        GATE -->|Pass| SMOKE
        SMOKE --> OIDC --> PUBLISH --> UPDATE
    end

    GH --> TEST
    UPDATE --> GH

    subgraph AWS["AWS Cloud - Mumbai"]
        ECR["Amazon ECR"]
        IAM["AWS IAM"]
        EKS["Amazon EKS Control Plane"]
        LOGS["CloudWatch Control Plane Logs"]

        subgraph CLUSTER["Kubernetes Cluster"]
            ARGO["ArgoCD"]
            DEPLOY["Helm Application Deployment"]
            SERVICE["ClusterIP Service"]
            HPA["Horizontal Pod Autoscaler"]
            PDB["Pod Disruption Budget"]
            NP["NetworkPolicy"]
            METRICS["Metrics Server"]
            POD1["Application Pod 1"]
            POD2["Application Pod 2"]

            ARGO --> DEPLOY
            DEPLOY --> POD1
            DEPLOY --> POD2
            SERVICE --> POD1
            SERVICE --> POD2
            METRICS --> HPA
            HPA --> DEPLOY
            PDB -.-> POD1
            PDB -.-> POD2
            NP -.-> POD1
            NP -.-> POD2
        end

        EKS --> CLUSTER
        EKS --> LOGS
        ECR --> POD1
        ECR --> POD2
    end

    OIDC --> IAM
    PUBLISH --> ECR
    GH --> ARGO

    TF["Terraform"] -.-> AWS
    ADMIN["Local Administrator"] --> PF["kubectl Port Forward"]
    PF --> SERVICE

    classDef source fill:#334155,stroke:#64748b,color:#ffffff
    classDef pipeline fill:#1e3a8a,stroke:#60a5fa,color:#ffffff
    classDef cloud fill:#92400e,stroke:#f59e0b,color:#ffffff
    classDef security fill:#14532d,stroke:#4ade80,color:#ffffff
    classDef failure fill:#991b1b,stroke:#f87171,color:#ffffff

    class DEV,GH,TF,ADMIN,PF source
    class TEST,BUILD,SMOKE,PUBLISH,UPDATE,ARGO,DEPLOY,SERVICE,HPA,METRICS,POD1,POD2 pipeline
    class ECR,IAM,EKS,LOGS cloud
    class SCAN,GATE,OIDC,PDB,NP security
    class FAIL failure
```

The diagram represents the logical application delivery workflow. Detailed VPC topology, private subnets, worker nodes, IAM configuration, and infrastructure design are available in the [Architecture Documentation](docs/architecture.md).

## Technology Stack

| Category | Technologies |
|---|---|
| Cloud Platform | Amazon Web Services |
| Infrastructure as Code | Terraform |
| Networking | VPC, Subnets, Route Tables, NAT Gateway, Internet Gateway |
| Container Orchestration | Amazon EKS, Kubernetes |
| Containerization | Docker |
| Container Registry | Amazon ECR |
| Continuous Integration | GitHub Actions |
| Continuous Delivery | ArgoCD, GitOps |
| Kubernetes Packaging | Helm |
| Application | Python, Flask, Gunicorn |
| Application Testing | Pytest |
| Security Scanning | Trivy, ECR Image Scanning |
| Cloud Authentication | IAM, GitHub OIDC, EKS Pod Identity |
| Autoscaling | HPA, Metrics Server |
| Logging | CloudWatch, Kubernetes Container Logs |
| Automation | PowerShell, AWS CLI, kubectl |

## Infrastructure Design

| Component | Configuration |
|---|---|
| AWS Region | ap-south-1 (Mumbai) |
| Kubernetes Version | 1.37 |
| VPC | 10.0.0.0/16 |
| Availability Zones | 2 |
| Public Subnets | 2 |
| Private Subnets | 2 |
| NAT Gateway | 1 |
| Worker Nodes | 2 |
| Worker Instance Type | c7i-flex.large |
| Worker Storage | 20 GiB encrypted gp3 |
| Application Namespace | eks-gitops-dev |
| Application Replicas | 2–5 |
| Application Service | ClusterIP |
| Infrastructure Management | Terraform |

Worker nodes operate in private subnets without public IP addresses. EKS public API access is restricted to an approved IPv4 CIDR, with private API access also enabled.

## CI/CD and GitOps Workflow

1. A developer pushes application changes to GitHub.
2. GitHub Actions executes Python unit tests.
3. A Docker image is built using the source commit SHA.
4. Trivy scans the container image for vulnerabilities.
5. The security gate blocks releases containing detected HIGH or CRITICAL vulnerabilities.
6. Container smoke tests validate application endpoints and runtime identity.
7. GitHub Actions authenticates to AWS using short-lived OIDC credentials.
8. The validated container image is published to Amazon ECR.
9. The pipeline updates the GitOps Helm values with the new image tag.
10. ArgoCD detects the Git configuration change and reconciles Kubernetes resources.
11. Kubernetes performs a rolling deployment using readiness and liveness probes.

The workflow separates application build and validation from declarative deployment management.

## Security Implementation

| Security Control | Implementation |
|---|---|
| CI Authentication | Short-lived GitHub OIDC credentials |
| AWS Account Protection | Expected account identity verification |
| ECR Publishing Permissions | Repository-scoped IAM policy |
| VPC CNI Permissions | Dedicated EKS Pod Identity role |
| Container Image Scanning | Trivy and ECR scan on push |
| Release Security Gate | Block detected HIGH and CRITICAL vulnerabilities |
| Image Tag Protection | Immutable ECR tags |
| Registry Encryption | AES256 |
| Worker Storage Encryption | Enabled |
| Instance Metadata Security | IMDSv2 required |
| Container User | Non-root UID 10001 |
| Privilege Escalation | Disabled |
| Root Filesystem | Read-only |
| Linux Capabilities | ALL dropped |
| Seccomp Profile | RuntimeDefault |
| Service Account Token | Automatic mounting disabled |
| Network Isolation | Kubernetes NetworkPolicy |
| EKS API Access | Restricted public CIDR and private endpoint |

The platform follows defense-in-depth principles across the CI pipeline, AWS infrastructure, container runtime, and Kubernetes network layer.

Security scanning is a point-in-time control and does not guarantee the absence of vulnerabilities.

## Kubernetes Resilience and Reliability

### Horizontal Pod Autoscaling

- Minimum replicas: 2
- Maximum replicas: 5
- Target CPU utilization: 60%
- Scale-down stabilization window: 300 seconds
- ArgoCD replica differences ignored to prevent conflicts with HPA

Load testing demonstrated automatic scale-up to five replicas and subsequent scale-down to two replicas after traffic removal.

### Rolling Deployment Strategy

- maxSurge: 1
- maxUnavailable: 0
- HTTP liveness probe
- HTTP readiness probe

### Pod Disruption Budget

The application requires at least one available replica during supported voluntary disruptions.

Both permitted eviction and blocked eviction behaviour were validated. The blocked eviction test used a dry-run request.

### GitOps Self-Healing

ArgoCD automatically reconciles live configuration drift with the desired configuration stored in Git.

Automated synchronization and self-healing are enabled. Automatic pruning is intentionally disabled.

### Image Retention

Amazon ECR expires eligible untagged images older than seven days.

Tagged application releases are retained to reduce the risk of removing rollback candidates. Lifecycle policy preview was performed before implementation.

## Testing and Validation Results

| Test Scenario | Observed Result |
|---|---|
| Python unit testing | 8 tests passed |
| Container smoke testing | Passed |
| GitHub Actions pipeline | Successful |
| ECR image publishing | Successful |
| ArgoCD deployment synchronization | Passed |
| Runtime security checks | Passed on both replicas |
| NetworkPolicy allowed traffic | Passed |
| NetworkPolicy denied traffic | Passed |
| HPA scale-up | 2 to 5 replicas |
| HPA scale-down | 5 to 2 replicas |
| PDB permitted eviction | Passed |
| PDB blocked eviction dry-run | Passed |
| ECR lifecycle policy preview | 0 eligible images at test time |
| Pod deletion recovery | Passed |
| Container process restart | Passed |
| Configuration drift recovery | Passed |
| Invalid image deployment | Existing healthy replicas retained |
| GitOps rollback | Passed |
| Final application validation | Passed |
| Terraform configuration reconciliation | No changes after lifecycle update |

These results represent controlled functional validation, not a production performance benchmark or availability certification.

## Failure Recovery Case Study

A nonexistent container image tag was intentionally introduced through the GitOps configuration.

```mermaid
flowchart LR
    A["Healthy Deployment"] --> B["Invalid Image Commit"]
    B --> C["ErrImagePull"]
    C --> D["ImagePullBackOff"]
    D --> E["Git Revert"]
    E --> F["ArgoCD Synchronization"]
    F --> G["Healthy Deployment Restored"]
```

### Observed Results

- Two existing healthy application replicas remained available.
- One additional pod failed to download the nonexistent image.
- Kubernetes prevented the failed rolling update from replacing the healthy replicas.
- Sampled application and health endpoint requests remained successful.
- ArgoCD reported Synced but Progressing during the failed deployment.
- Git revert restored the original valid image configuration.
- ArgoCD automatically reconciled the rollback.
- The failed ReplicaSet scaled down to zero replicas.
- The deployment returned to Synced and Healthy.

| Git Event | Commit |
|---|---|
| Intentional failure | `141bbef` |
| GitOps rollback | `db1e046` |
| Recovery documentation | `91a79c5` |

Full evidence: [Failure Recovery and GitOps Rollback](docs/failure-recovery.md).

## Repository Structure

```text
aws-eks-gitops-platform/
├── .github/
│   └── workflows/
│       └── ci.yaml
├── app/
│   ├── app.py
│   ├── Dockerfile
