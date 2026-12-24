# Kubernetes Autoscaling with AWS EKS and ArgoCD

## 1. Objective

Implement CPU-based horizontal pod autoscaling on AWS EKS while preventing replica management conflicts between Kubernetes HPA and ArgoCD.

## 2. Architecture

- AWS EKS: Kubernetes infrastructure.
- AWS managed Metrics Server: CPU and memory metrics collection.
- Horizontal Pod Autoscaler: Dynamic application replica management.
- Helm: Kubernetes resource templating.
- ArgoCD: Automated GitOps deployment and reconciliation.
- GitHub: Source of truth for application configuration.
- AWS VPC CNI NetworkPolicy: Restricted application network access.

## 3. Metrics Server Implementation

Metrics Server was installed using Terraform as an AWS managed EKS add-on.

- Add-on name: metrics-server
- Version: v0.9.2-eksbuild.1
- Infrastructure management: Terraform

Validation confirmed that the add-on was active, the Metrics API was available, and kubectl top returned node and pod resource metrics.

## 4. HPA Configuration

| Parameter | Value |
|---|---|
| API version | autoscaling/v2 |
| Target Deployment | eks-gitops-app |
| Namespace | eks-gitops-dev |
| Minimum replicas | 2 |
| Maximum replicas | 5 |
| CPU utilization target | 60% |
| CPU request per container | 100m |
| CPU limit per container | 500m |
| Scale-up stabilization | 0 seconds |
| Scale-up policy | Maximum 2 pods per 60 seconds |
| Scale-down stabilization | 300 seconds |
| Scale-down policy | Maximum 1 pod per 60 seconds |

## 5. Helm Integration

The HPA template is conditionally rendered using autoscaling.enabled.

Autoscaling is disabled in the default chart values and enabled in the development environment values.

The Deployment template omits spec.replicas when autoscaling is enabled, allowing HPA to manage the replica count.

## 6. ArgoCD Integration

The ArgoCD AppProject resource whitelist was updated to permit HorizontalPodAutoscaler resources from the autoscaling API group.

The Application configuration was updated with:

- ignoreDifferences targeting /spec/replicas for the application Deployment.
- RespectIgnoreDifferences=true.
- Automated synchronization enabled.
- Self-healing enabled.

This configuration prevents ArgoCD from treating HPA-managed replica changes as unwanted configuration drift.

The AppProject and Application bootstrap configurations were applied before pushing the Helm changes.

## 7. Load Testing

Testing date: 24 December 2026.

A temporary BusyBox 1.37.0 pod was created in the application namespace.

The pod used the access=allowed label to comply with the existing NetworkPolicy.

Four parallel HTTP request loops generated application traffic through the internal Kubernetes Service.

The load generator was deleted after scale-up verification.

## 8. Observed Results

| Test stage | CPU utilization | Replicas |
|---|---|---|
| Initial baseline | 1% | 2 |
| First scale-up | Above target | 4 |
| Peak observed CPU | 204% | 4 |
| Maximum scaling | Above target | 5 |
| Load removed | 1% | 5 |
| First scale-down | 1% | 4 |
| Second scale-down | 1% | 3 |
| Final state | 1% | 2 |

All five application replicas were ready during maximum scaling, with zero observed container restarts.

HPA events confirmed successful automatic scale-up and scale-down.

The scale-down events occurred approximately 60 seconds apart, matching the configured scaling policy.

ArgoCD reported Synced and Healthy at the observed baseline, maximum scaling and final verification stages.

## 9. Validation Commands

```bash
kubectl get hpa -n eks-gitops-dev
kubectl describe hpa eks-gitops-app-hpa -n eks-gitops-dev
kubectl get deployment,pods -n eks-gitops-dev
kubectl top pods -n eks-gitops-dev
kubectl get application eks-gitops-app -n argocd
```

## 10. Git Implementation References

- Metrics Server implementation: daa8ae4
- HPA and ArgoCD integration: 10f092e

## 11. Limitations and Future Improvements

- This was a functional autoscaling test, not a production capacity benchmark.
- CPU thresholds and replica limits were selected for the development environment and require production workload benchmarking.
- Memory-based and custom-metric autoscaling were not tested.
- HPA scales application pods, not EKS worker nodes.
- Cluster Autoscaler and Karpenter are not currently configured.
- A fresh Git synchronization during active scaling was not separately tested.
- The temporary load generator did not have explicit resource requests or limits.
- Disabling HPA requires removing the replica ignore rule and removing the HPA resource through controlled pruning or manual deletion.
- The HPA rollback procedure has not been tested.

## 12. Conclusion

CPU-based horizontal autoscaling was successfully implemented and validated on AWS EKS.

The application automatically scaled from two to five replicas under HTTP load and returned to two replicas after traffic stopped.

ArgoCD remained synchronized and healthy at the observed verification stages, demonstrating successful coexistence of GitOps reconciliation and dynamic replica management.
