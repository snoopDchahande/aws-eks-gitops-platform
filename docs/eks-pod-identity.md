# EKS Pod Identity and IAM Least Privilege

## 1. Objective

Implement workload-level AWS authentication using EKS Pod Identity and remove unnecessary VPC CNI permissions from the EKS worker node IAM role.

## 2. Initial Architecture

The worker node IAM role initially contained:

- AmazonEKSWorkerNodePolicy
- AmazonEC2ContainerRegistryPullOnly
- AmazonEKS_CNI_Policy

The VPC CNI could use node-level IAM credentials to manage AWS networking resources.

## 3. Implemented Architecture

A dedicated IAM role was created for the VPC CNI.

| Component | Configuration |
|---|---|
| Cluster | eks-gitops-dev |
| AWS Region | ap-south-1 |
| Namespace | kube-system |
| Service Account | aws-node |
| Dedicated IAM Role | eks-gitops-dev-vpc-cni-role |
| IAM Policy | AmazonEKS_CNI_Policy |
| Authentication | EKS Pod Identity |
| Identity Agent | EKS managed add-on |

The Pod Identity association is managed through the Terraform VPC CNI add-on resource.

## 4. Implementation Steps

1. Created a dedicated VPC CNI IAM role.
2. Configured trust for pods.eks.amazonaws.com.
3. Attached AmazonEKS_CNI_Policy to the dedicated role.
4. Installed the EKS Pod Identity Agent.
5. Configured the Pod Identity association for the aws-node service account.
6. Verified credential-related environment variable injection.
7. Verified actual IAM role usage through AWS CloudTrail.
8. Updated Terraform resource dependencies.
9. Removed AmazonEKS_CNI_Policy from the worker node role.
10. Validated cluster health and new pod networking.

## 5. Terraform Changes

| File | Change |
|---|---|
| pod-identity.tf | Dedicated VPC CNI IAM role and policy attachment |
| addons.tf | Pod Identity Agent and VPC CNI association |
| iam.tf | Removed node-level CNI policy attachment |
| nodegroup.tf | Updated resource dependencies |

The final Terraform plan contained:

- 0 resources to add
- 0 resources to change
- 1 resource to destroy

Only the worker node CNI policy attachment was removed.

## 6. Troubleshooting

### Terraform Circular Dependency

During dependency restructuring, Terraform validation failed because the EKS node group and Pod Identity Agent depended on each other.

The dependency blocks were corrected to establish the following intended provisioning order:

1. EKS control plane and required IAM permissions
2. Pod Identity Agent
3. VPC CNI add-on and Pod Identity association
4. Worker node group
5. CoreDNS and kube-proxy

Terraform validation and the subsequent apply completed successfully on the existing cluster.

## 7. CloudTrail Verification

CloudTrail recorded two AssumeRoleForPodIdentity events without reported errors.

Actual usage of the dedicated VPC CNI IAM role was independently confirmed through the following EC2 API events:

| API Operation | Successful Events |
|---|---:|
| DescribeNetworkInterfaces | 4 |
| ModifyNetworkInterfaceAttribute | 4 |
| DescribeSubnets | 4 |
| Total | 12 |

All twelve events identified the dedicated VPC CNI role as the session issuer and contained no reported error code.

## 8. Post-Implementation Validation

| Validation | Result |
|---|---|
| Worker node IAM policies | Only WorkerNodePolicy and ECRPullOnly retained |
| Dedicated CNI IAM policy | Retained |
| Worker nodes | 2/2 Ready |
| System pods | 8/8 Running |
| Application replicas | 2/2 Running |
| ArgoCD synchronization | Synced |
| ArgoCD application health | Healthy |
| New test pod creation | Passed |
| Pod IP allocation | 10.0.11.250 |
| Kubernetes DNS resolution | Passed |
| Application health endpoint | Passed |
| Application readiness endpoint | Passed |

A temporary BusyBox container was used to validate networking without modifying the application deployment.

## 9. Security Benefits

- Reduced worker node IAM permissions.
- Separation of node-level and workload-level permissions.
- Temporary AWS credentials instead of static access keys.
- Improved IAM activity traceability through CloudTrail.
- Terraform-managed IAM configuration.
- Reduced exposure of AWS networking permissions.

## 10. Known Limitations

- Fresh cluster provisioning with the revised dependency order has not yet been tested.
- Add-on readiness before worker node creation requires further validation.
- The networking test verified new pod IP allocation on one worker node, DNS resolution and service connectivity, but did not explicitly force new ENI allocation.
- CloudTrail role usage evidence was collected before removing the node-level CNI policy.
- The dedicated role uses an AWS-managed CNI policy rather than a custom, further-restricted IAM policy.

## 11. Conclusion

EKS Pod Identity was successfully implemented on the existing cluster. The worker node CNI policy was removed, and subsequent cluster health and application networking tests passed.

**Implementation Date:** December 24, 2026
