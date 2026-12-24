
# Kubernetes Pod Disruption Budget (PDB)

## 1. Objective

Implement a Kubernetes Pod Disruption Budget using Helm
and ArgoCD to protect application availability during
voluntary pod disruptions.

## 2. Architecture

- Platform: Amazon EKS
- Namespace: eks-gitops-dev
- Deployment: eks-gitops-app
- PDB: eks-gitops-app-pdb
- Deployment management: ArgoCD
- Configuration management: Helm
- Autoscaling: Kubernetes HPA

## 3. PDB Configuration

The PDB is managed through the Helm chart and environment
specific GitOps values.

### Helm Template

helm/eks-gitops-app/templates/pdb.yaml

### Development Environment

```yaml
podDisruptionBudget:
  enabled: true
  minAvailable: 1
```

### Configuration Details

| Parameter | Value |
|---|---|
| API Version | policy/v1 |
| Kind | PodDisruptionBudget |
| Minimum Available | 1 |
| Pod Selector | app=eks-gitops-app |
| HPA Minimum Replicas | 2 |
| HPA Maximum Replicas | 5 |

## 4. GitOps Integration

The ArgoCD AppProject permits PodDisruptionBudget
resources from the policy API group.

Configuration changes are committed to GitHub and
automatically synchronized by ArgoCD.

No manual PDB patching is required.

## 5. Test 1 - Allowed Eviction

Initial configuration:

- Healthy pods: 2
- Minimum available: 1
- Allowed disruptions: 1

A voluntary eviction request was submitted using
the Kubernetes Eviction API.

### Observed Results

- API response: HTTP 201 Success
- Evicted pod suffix: 6crvw
- Replacement pod suffix: trnkt
- Unaffected pod suffix: sqn4t
- Deployment recovered automatically.
- Both application pods became Ready.
- Both pods were running on different worker nodes.
- ArgoCD remained Synced and Healthy.

Result: PASSED

## 6. Test 2 - Blocked Eviction

The PDB configuration was temporarily changed through Git:

```yaml
podDisruptionBudget:
  enabled: true
  minAvailable: 2
```

After ArgoCD synchronization:

- Current healthy pods: 2
- Desired healthy pods: 2
- Allowed disruptions: 0

A server-side dry-run eviction request was submitted
using the Kubernetes Eviction API.

### Observed Results

- API response: TooManyRequests (HTTP 429)
- Eviction rejected due to PDB violation.
- No actual pod eviction was requested during this test.

Result: PASSED

## 7. Troubleshooting

### Missing PowerShell Variable

The initial eviction request failed because the pod name
variable was not initialized in the current terminal.

Resolution:

Initialize the pod name before generating the JSON request.

### JSON Encoding Error

PowerShell introduced a UTF-8 Byte Order Mark (BOM)
when submitting the JSON request through a pipeline.

The Kubernetes API rejected the request with BadRequest.

Resolution:

Write the JSON request to a temporary UTF-8 file
without BOM using System.Text.UTF8Encoding.

Submit the request using kubectl create with the file.

### Kubernetes Watch Connection

A temporary watch stream connection interruption occurred.

Connectivity verification confirmed that the existing
public IP was already authorized.

No Terraform infrastructure modification was required.

## 8. Configuration Restoration

The temporary strict PDB configuration was reverted
using Git revert.

ArgoCD automatically restored minAvailable to 1.

### Final Verified State

| Parameter | Result |
|---|---|
| Minimum Available | 1 |
| Current Healthy | 2 |
| Desired Healthy | 1 |
| Total Pods | 2 |
| Allowed Disruptions | 1 |
| ArgoCD Sync | Synced |
| ArgoCD Health | Healthy |

## 9. Validation Commands

```bash
kubectl get pdb -n eks-gitops-dev

kubectl describe pdb eks-gitops-app-pdb -n eks-gitops-dev

kubectl get pods -n eks-gitops-dev -o wide

kubectl rollout status deployment/eks-gitops-app -n eks-gitops-dev

kubectl get application eks-gitops-app -n argocd
```

## 10. Git Commit History

| Commit | Description |
|---|---|
| 0dbadea | Implement PDB using Helm and GitOps |
| 1ddfef5 | Temporarily enforce strict PDB |
| e2bf31b | Restore original PDB configuration |

## 11. Limitations

- PDB protects against voluntary disruptions through
  the Kubernetes Eviction API.
- PDB does not prevent direct pod deletion.
- PDB does not prevent unexpected node failures.
- PDB does not restrict HPA scale-down operations.
- Continuous HTTP availability during eviction was not tested.
- Actual worker node drain testing was not performed.
- Pod placement across different nodes was observed but
  is not guaranteed by the PDB.
- The blocked eviction test used server-side dry-run.

## 12. Conclusion

Successfully implemented and validated Kubernetes
Pod Disruption Budget protection using Helm and ArgoCD.

Allowed eviction, automatic pod recovery, blocked
eviction validation and GitOps-based configuration
restoration were successfully demonstrated.
