# Platform Architecture

## 1. Architecture Overview

The platform implements a production-oriented application delivery workflow on Amazon EKS using Terraform, GitHub Actions, Amazon ECR, Helm, and ArgoCD.

Infrastructure provisioning, application delivery, security validation, deployment reconciliation, and application resilience are managed through declarative configuration and automation.

## 2. End-to-End Architecture

```mermaid
flowchart TB
    DEV["Developer"] --> GH["GitHub Repository"]

    subgraph CI["GitHub Actions CI Pipeline"]
        TEST["Python Unit Tests"]
        BUILD["Docker Image Build"]
        SCAN["Trivy Vulnerability Scan"]
        GATE["HIGH / CRITICAL Security Gate"]
        SMOKE["Container Smoke Tests"]
        AUTH["AWS OIDC Authentication"]
        PUSH["Publish Container Image"]
        UPDATE["Update GitOps Helm Values"]

        TEST --> BUILD --> SCAN --> GATE
        GATE --> SMOKE --> AUTH --> PUSH --> UPDATE
    end

    GH --> TEST
    UPDATE --> GH

    subgraph AWS["AWS Cloud - Mumbai Region"]
        IAM["IAM Roles and OIDC Provider"]
        ECR["Amazon ECR - Immutable SHA Tags"]
        CW["CloudWatch Control Plane Logs"]
        CP["Amazon EKS Managed Control Plane"]

        subgraph VPC["VPC - 10.0.0.0/16"]
            IGW["Internet Gateway"]

            subgraph PUBLIC["Public Subnets - Two AZs"]
                NAT["Single NAT Gateway"]
            end

            subgraph PRIVATE["Private Subnets - Two AZs"]
                NODE1["Worker Node - AZ A"]
                NODE2["Worker Node - AZ B"]
            end

            NAT --> IGW
            NODE1 --> NAT
            NODE2 --> NAT
        end

        subgraph K8S["Kubernetes Workloads"]
            ARGO["ArgoCD"]
            DEPLOY["Application Deployment"]
            SVC["ClusterIP Service"]
            CONFIG["ConfigMap"]
            HPA["Horizontal Pod Autoscaler"]
            METRICS["Metrics Server"]
            PDB["Pod Disruption Budget"]
            NP["NetworkPolicy"]
            POD1["Application Pod 1"]
            POD2["Application Pod 2"]

            ARGO --> DEPLOY
            ARGO --> CONFIG
            ARGO --> SVC
            ARGO --> HPA
            ARGO --> PDB
            ARGO --> NP

            DEPLOY --> POD1
            DEPLOY --> POD2
            SVC --> POD1
            SVC --> POD2
            CONFIG --> POD1
            CONFIG --> POD2
            METRICS --> HPA
            HPA --> DEPLOY
            PDB -.-> POD1
            PDB -.-> POD2
            NP -.-> POD1
            NP -.-> POD2
        end

        CP --> NODE1
        CP --> NODE2
        CP --> CW

        NODE1 -.-> POD1
        NODE2 -.-> POD2
        ECR --> NODE1
        ECR --> NODE2
    end

    AUTH --> IAM
    PUSH --> ECR
    GH --> ARGO

    TF["Terraform Infrastructure as Code"] -.-> AWS
    USER["Local Administrator"] --> PF["kubectl Port Forward"]
    PF --> SVC
    PF --> ARGO

    classDef source fill:#334155,stroke:#64748b,color:#ffffff
    classDef pipeline fill:#1e3a8a,stroke:#60a5fa,color:#ffffff
    classDef aws fill:#92400e,stroke:#f59e0b,color:#ffffff
    classDef kubernetes fill:#1e40af,stroke:#60a5fa,color:#ffffff
    classDef security fill:#14532d,stroke:#4ade80,color:#ffffff

    class DEV,GH,TF,USER,PF source
    class TEST,BUILD,SMOKE,PUSH,UPDATE pipeline
    class IAM,ECR,CW,CP,IGW,NAT,NODE1,NODE2 aws
    class ARGO,DEPLOY,SVC,CONFIG,POD1,POD2,HPA,METRICS kubernetes
    class SCAN,GATE,AUTH,PDB,NP security
```

The two application pods represent the observed baseline deployment. Their placement across separate worker nodes was observed during testing but is not guaranteed by a dedicated topology spread constraint.

## 3. AWS Network Architecture

| Component | Configuration |
|---|---|
| AWS Region | ap-south-1 |
| VPC CIDR | 10.0.0.0/16 |
| Public Subnet A | 10.0.1.0/24 |
| Public Subnet B | 10.0.2.0/24 |
| Private Subnet A | 10.0.11.0/24 |
| Private Subnet B | 10.0.12.0/24 |
| Internet Gateway | 1 |
| NAT Gateway | 1 |
| EKS Worker Nodes | 2 |
| Worker Instance Type | c7i-flex.large |
| Worker Node Storage | 20 GiB encrypted gp3 |
| EKS Version | 1.37 |

Worker nodes are deployed in private subnets without public IP addresses.

The NAT Gateway provides outbound internet connectivity. The EKS API supports private access and restricted public access using an approved IPv4 CIDR.

A single NAT Gateway was selected to reduce development environment costs. It remains a potential availability bottleneck.

## 4. Continuous Integration Workflow

```mermaid
flowchart LR
    A["Application Change"] --> B["Unit Tests"]
    B --> C["Docker Build"]
    C --> D["Trivy Scan"]
    D --> E{"Security Gate"}
    E -->|Fail| F["Stop Pipeline"]
    E -->|Pass| G["Smoke Tests"]
    G --> H["AWS OIDC"]
    H --> I["Publish to ECR"]
    I --> J["Update GitOps Values"]
    J --> K["ArgoCD Reconciliation"]
    K --> L["EKS Deployment"]
```

Application images are identified using Git commit SHA tags. Amazon ECR tag immutability prevents an existing image tag from being overwritten.

The publishing workflow verifies the AWS account identity and uses short-lived AWS credentials obtained through GitHub OIDC.

## 5. GitOps Architecture

ArgoCD continuously compares the desired configuration stored in Git with the live Kubernetes resources.

| Feature | Implementation |
|---|---|
| Source of Truth | GitHub main branch |
| Deployment Packaging | Helm |
| Environment Configuration | gitops/environments/dev/values.yaml |
| Automated Synchronization | Enabled |
| Self-Healing | Enabled |
| Automatic Pruning | Disabled |
| Application Project | Restricted repository and namespace |
| Replica Management | HPA with ArgoCD ignoreDifferences |
| Rollback | Git revert |

The HPA manages Deployment replica counts independently of ArgoCD to avoid conflicting reconciliation behaviour.

## 6. Security Architecture

| Security Layer | Implementation |
|---|---|
| CI Security | Trivy vulnerability scanning |
| Release Gate | HIGH and CRITICAL vulnerability blocking |
