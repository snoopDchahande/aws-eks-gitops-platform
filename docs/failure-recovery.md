# Kubernetes Failure Recovery and GitOps Rollback

## 1. Objective

Validate application resilience, Kubernetes self-healing, configuration drift detection, failed deployment protection, and GitOps-based recovery through controlled failure scenarios on AWS EKS.

## 2. Test Environment

| Component | Configuration |
|---|---|
| AWS Region | ap-south-1 (Mumbai) |
| EKS Cluster | eks-gitops-dev |
| Kubernetes Version | 1.37 |
| Worker Nodes | 2 |
| Namespace | eks-gitops-dev |
| Application | eks-gitops-app |
| Container Registry | Amazon ECR |
| Deployment Management | Helm and ArgoCD |
| Service Type | ClusterIP |
| HPA | Minimum 2, maximum 5 replicas |
| CPU Target | 60% |
| PDB | Minimum 1 available replica |

Testing was performed on December 24–25, 2026.

## 3. Baseline Validation

Before failure injection:

- Both worker nodes were Ready.
- Both application replicas were Running and Ready.
- ArgoCD reported Synced and Healthy.
- Application, health, and readiness endpoints responded successfully.
- Git working tree was clean.

## 4. Scenario 1: Pod Failure Recovery

### Objective

Validate automatic pod replacement by the Kubernetes ReplicaSet controller.

### Failure Injection

Manually deleted the application pod:

`eks-gitops-app-b4875b6d8-trnkt`

### Observed Behaviour

- The selected pod entered Terminating state.
- The ReplicaSet created a replacement pod.
- The replacement progressed through Pending, ContainerCreating, and Running.
- The replacement became Ready approximately six seconds after entering Running state.
- The deployment returned to two available replicas.

### Replacement Pod

`eks-gitops-app-b4875b6d8-4t9pg`

### Troubleshooting

The local kubectl port-forward connection became unavailable during the test. Restarting port-forward restored local application access.

This demonstrated a limitation of pod-backed port-forward sessions rather than establishing a Kubernetes Service outage.

### Result

PASS — Automatic pod replacement verified.

## 5. Scenario 2: Container Process Failure

### Objective

Validate container restart behaviour without replacing the entire pod.

### Failure Injection

Sent SIGTERM to the Gunicorn master process running as PID 1 inside the replacement pod.

### Observed Behaviour

| Parameter | Before | After |
|---|---|---|
| Pod UID | Unchanged | Unchanged |
| Container ID | Original | New |
| Restart Count | 0 | 1 |
| Readiness | Ready | Ready after recovery |

The Gunicorn process performed a graceful shutdown with exit code 0.

The kubelet restarted the container under the Deployment's Always restart policy.

Previous container logs confirmed receipt of SIGTERM and worker shutdown.

### Result

PASS — Container restart and readiness recovery verified.

This test demonstrates process termination recovery, not an OOMKill or liveness-probe-triggered restart.

## 6. Scenario 3: ArgoCD Configuration Drift

### Objective

Validate automatic reconciliation of unauthorized or unintended live configuration changes.

### Failure Injection

Manually patched the application ConfigMap:

`APP_ENV: dev` → `APP_ENV: drift-test`

The Git configuration remained unchanged.

### Observed ConfigMap Transition

`dev` → `drift-test` → `dev`

### Observed ArgoCD Transition

`Synced` → `OutOfSync` → `Synced`

ArgoCD automatically restored the desired configuration without manual synchronization.

### Result

PASS — Configuration drift detection and automatic self-healing verified.

Existing container environment variables are not automatically refreshed when a ConfigMap changes.

## 7. Scenario 4: Invalid Image Deployment

### Objective

Validate rolling update protection when a new application image cannot be downloaded.

### Deployment Strategy

- Type: RollingUpdate
- maxSurge: 1
- maxUnavailable: 0

### Failure Injection

Updated the GitOps image tag to:

`failure-test-invalid-image`

Amazon ECR confirmed that the image tag did not exist.

### Failure Commit

`141bbefc8345dd6a9271d21322462fb4f63d5657`

### Observed Behaviour

| Component | Result |
|---|---|
| Existing healthy pods | 2 |
| New failed pods | 1 |
| Available replicas | 2 |
| New pod status | ErrImagePull / ImagePullBackOff |
| ArgoCD sync | Synced |
| ArgoCD health | Progressing |
| Application endpoint | Accessible |
| Health endpoint | Healthy |

### Root Cause

Kubelet events confirmed that the requested container image could not be found in Amazon ECR.

Helm lint passed because syntactically valid image references do not guarantee that the referenced image exists.

### Result

PASS — Existing healthy replicas were retained during the failed rolling deployment.

## 8. Scenario 5: GitOps Rollback

### Objective

Restore the last known working application configuration while preserving Git audit history.

### Recovery Method

Reverted the failed Git commit using git revert and pushed the resulting commit to the main branch.

### Rollback Commit

`db1e04689c102e0f101008af1b43e061aa3ae8f0`

### Restored Image Tag

`2e6aa6c9ac16b7054e62528dcc3acc7c92cbd035`

### Observed Behaviour

- ArgoCD synchronized the restored Git configuration.
- The failed ReplicaSet scaled down to zero replicas.
- The original healthy ReplicaSet retained two replicas.
- Deployment rollout completed successfully.
- ArgoCD returned to Synced and Healthy.
- Application, health, and readiness endpoints responded successfully.

### Result

PASS — GitOps-based rollback and application recovery verified.

No direct Kubernetes rollout undo or manual deletion of the failed pod was required.

## 9. Final Validation

| Validation | Result |
|---|---|
| Worker nodes Ready | 2/2 |
| Deployment available | 2/2 |
| Application pods Running | 2/2 |
| Service backend endpoints | 2 |
| HPA configuration | Minimum 2, maximum 5 |
| HPA CPU utilization | 1% against 60% target |
| PDB allowed disruptions | 1 |
| ConfigMap environment | dev |
| Application version | Original SHA restored |
| ArgoCD sync | Synced |
| ArgoCD health | Healthy |
| Helm lint | Passed |

One container retained a restart count of 1 due to the intentional process termination test.

## 10. Test Summary

| Scenario | Result |
|---|---|
| Baseline health validation | PASS |
| Pod failure recovery | PASS |
| Container process recovery | PASS |
| Configuration drift reconciliation | PASS |
| Failed rolling deployment protection | PASS |
| GitOps rollback | PASS |
| Final recovery validation | PASS |

## 11. Limitations and Future Improvements

- Continuous zero-downtime availability was not measured.
- HTTP endpoint checks were sampled through kubectl port-forward.
- Complete worker node failure and availability zone failure were not tested.
- Direct pod deletion does not validate Pod Disruption Budget enforcement.
- The container termination test was a graceful SIGTERM rather than an unexpected application crash.
- Automatic rollback based on application health metrics was not implemented.
- The invalid image rollout was reverted manually through Git.
- The environment is a production-oriented development platform, not a certified production deployment.

Future improvements include continuous synthetic monitoring, automated incident detection, metric-driven remediation, and controlled infrastructure failure testing.

## 12. Conclusion

The platform successfully demonstrated Kubernetes pod replacement, container restart recovery, ArgoCD self-healing, failed rolling deployment protection, and GitOps-based rollback.

All tested application resources returned to their expected healthy state following controlled failure injection.
