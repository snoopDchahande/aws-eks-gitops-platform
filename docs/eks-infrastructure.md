# AWS EKS Infrastructure and Troubleshooting

## 1. Infrastructure Overview

| Component | Configuration |
|---|---|
| AWS Region | ap-southeast-2 |
| Kubernetes Version | 1.37 |
| Availability Zones | 2 |
| Worker Nodes | 2 |
| Instance Type | c7i-flex.large |
| Operating System | Amazon Linux 2023 |
| Container Runtime | containerd |
| Infrastructure Management | Terraform |

## 2. Security Configuration

- Worker nodes deployed in private subnets.
- Restricted public Kubernetes API access.
- Private Kubernetes API endpoint enabled.
- Encrypted gp3 EBS volumes.
- IMDSv2 enforced.
- IAM roles for control plane and worker nodes.
- Control plane logging enabled.

## 3. Incident: EKS Node Group Creation Failure

**Error:** AsgInstanceLaunchFailures

**Root Cause:** The selected t3.medium instance type was not eligible under the AWS Free Plan.

## 4. Troubleshooting and Resolution

1. Investigated node group health using AWS CLI.
2. Identified the EC2 instance eligibility restriction.
3. Retrieved Free Tier eligible instance types.
4. Verified instance offerings across Availability Zones.
5. Verified revised EC2 pricing.
6. Updated Terraform configuration to c7i-flex.large.
7. Generated and reviewed a recovery plan.
8. Replaced the failed node group using Terraform.
9. Successfully installed managed EKS add-ons.

## 5. Final Validation

| Validation | Result |
|---|---|
| EKS Node Group | ACTIVE |
| Worker Nodes | 2/2 Ready |
| System Pods | 6/6 Running |
| Pod Restarts | 0 |
| Terraform Resources | 30 |
| Infrastructure Drift | None detected |
| VPC CNI | Installed |
| CoreDNS | Installed |
| kube-proxy | Installed |

## 6. Lessons Learned

- Verify account-level instance eligibility before provisioning.
- Investigate root causes before retrying failed deployments.
- Use Terraform recovery plans instead of manually deleting managed resources.
- Validate infrastructure and Kubernetes health after deployment.

## 7. Future Improvements

- Implement remote Terraform state with state locking.
- Configure dedicated IAM permissions for VPC CNI.
- Improve NAT Gateway availability.
- Implement automated infrastructure cost monitoring.