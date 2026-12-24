# Kubernetes NetworkPolicy and Network Isolation

## 1. Objective

Implement application-level network isolation in Amazon EKS using Kubernetes NetworkPolicy, AWS VPC CNI, Helm, Terraform, and ArgoCD.

The objective is to restrict unauthorized inbound traffic and prevent unnecessary outbound connections from application workloads.

## 2. Technology Stack

| Component | Responsibility |
|---|---|
| Amazon EKS | Kubernetes infrastructure |
| AWS VPC CNI | NetworkPolicy enforcement |
| Terraform | CNI configuration management |
| Kubernetes NetworkPolicy | Network traffic restrictions |
| Helm | Reusable NetworkPolicy configuration |
| ArgoCD | Automated GitOps deployment |
| BusyBox | Network connectivity testing |

## 3. Infrastructure Configuration

AWS VPC CNI network policy enforcement was enabled through Terraform.

File: `terraform/addons.tf`

```hcl
configuration_values = jsonencode({
  enableNetworkPolicy = "true"
})
```

The configuration was applied as an in-place update without replacing infrastructure resources.

### Validation

- Terraform validation passed.
- Terraform plan: 0 additions, 1 change, 0 deletions.
- Terraform apply completed successfully.
- AWS VPC CNI DaemonSet rollout completed.
- Network policy agent confirmed `--enable-network-policy=true`.
- Both worker nodes remained Ready.
- Existing application and ArgoCD workloads remained healthy.

## 4. NetworkPolicy Design

The NetworkPolicy selects application pods using the following label:

```yaml
app: eks-gitops-app
```

### Ingress Rules

Allow TCP traffic on application port 8080 only from pods in the same namespace with the following label:

```yaml
access: allowed
```

Other pod-originated ingress traffic is denied unless permitted by another applicable policy or Kubernetes networking exceptions.

### Egress Rules

```yaml
egress: []
```

Application pods are isolated for new outbound connections. Response traffic for permitted inbound connections remains allowed.

## 5. Helm Integration

The NetworkPolicy was implemented as a reusable Helm template.

### Files

- `helm/eks-gitops-app/templates/networkpolicy.yaml`
- `helm/eks-gitops-app/values.yaml`
- `gitops/environments/dev/values.yaml`

NetworkPolicy is disabled by default in the base Helm values.

```yaml
networkPolicy:
  enabled: false
```

It is explicitly enabled for the development environment.

```yaml
networkPolicy:
  enabled: true
```

This allows environment-specific network security configuration.

Helm lint and template rendering completed successfully.

## 6. ArgoCD Integration

The ArgoCD AppProject namespace resource whitelist was updated to permit NetworkPolicy management.

File: `argocd/projects/eks-gitops-project.yaml`

```yaml
- group: networking.k8s.io
  kind: NetworkPolicy
```

The updated AppProject was applied before deploying the application NetworkPolicy.

The NetworkPolicy was subsequently deployed automatically through ArgoCD after pushing the configuration to GitHub.

Implementation commit: `a830adc`

ArgoCD synchronization transition:

```text
Synced -> OutOfSync -> Synced
```

The application remained Healthy during synchronization.

## 7. Baseline Connectivity Testing

Before deploying the NetworkPolicy, two temporary BusyBox client pods were created.

| Client | Namespace | Label |
|---|---|---|
| trusted-client | eks-gitops-dev | access=allowed |
| untrusted-client | eks-gitops-dev | access=denied |

Both clients successfully accessed the application health endpoint before policy deployment.

| Client | Response | Exit code |
|---|---|---|
| Trusted | Healthy | 0 |
| Untrusted | Healthy | 0 |

This established a working connectivity baseline for the Service-level ingress tests.

## 8. NetworkPolicy Enforcement Testing

Testing performed on December 24, 2026.

| Test scenario | Expected | Actual | Result |
|---|---|---|---|
| Trusted client via Service | Allowed | Healthy | PASS |
| Untrusted client via Service | Blocked | Timeout | PASS |
| Trusted client same node | Allowed | Healthy | PASS |
| Trusted client cross node | Allowed | Healthy | PASS |
| Untrusted client same node | Blocked | Timeout | PASS |
| Untrusted client cross node | Blocked | Timeout | PASS |
| Cross-namespace client with allowed label | Blocked | Timeout | PASS |
| Application TCP egress to CoreDNS | Blocked | Timeout | PASS |

Total: 8 out of 8 planned test scenarios passed.

### Cross-Node Validation

Application replicas were running on two different worker nodes.

Both replicas were tested individually using their Pod IP addresses.

Trusted traffic succeeded across both nodes, while untrusted traffic timed out.

### Cross-Namespace Validation

A temporary client was created in the default namespace with the `access=allowed` label.

The client successfully resolved the application Service DNS name but could not establish an HTTP connection.

This demonstrated that the tested client was not permitted by the same-namespace pod selector.

### Egress Validation

The CoreDNS Service was selected as the TCP connectivity test destination.

- Destination: 172.20.0.10
- Protocol: TCP
- Port: 53

The trusted client successfully established a TCP connection with exit code 0.

The application pod attempted the same connection using a Python socket and received a timeout with exit code 1.

This result is consistent with the configured egress restriction.

## 9. Cleanup and Final Validation

All temporary testing pods were removed.

Final cluster state:

- Application replicas: 2/2 Ready.
- Application container restarts: 0.
- ArgoCD synchronization: Synced.
- ArgoCD health: Healthy.
- NetworkPolicy: Present.

## 10. Security Benefits

- Reduced application network exposure.
- Restricted unauthorized pod-to-pod communication.
- Reduced opportunities for lateral movement.
- Restricted unnecessary outbound connections.
- Environment-specific security configuration.
- Version-controlled network security policies.
- Automated deployment through GitOps.

## 11. Limitations and Production Considerations

- Label-based network authorization is not a replacement for application authentication or authorization.
- Kubernetes RBAC and admission policies should restrict unauthorized modification of trusted labels.
- AWS VPC CNI standard enforcement mode may temporarily allow traffic during pod initialization before policy rules are installed.
- NetworkPolicy rules are additive. Additional policies may permit traffic.
- Kubernetes NetworkPolicy does not eliminate all node-originated traffic exceptions.
- Egress testing covered one application replica and one TCP destination.
- Application-specific egress connectivity was not recorded before policy deployment.
- Cross-namespace and direct Pod IP tests did not have separate pre-deployment baselines.
- Future application dependencies may require explicit DNS, database, monitoring, or external API egress rules.
- Monitoring and ingress controller integration may require additional ingress rules.

## 12. Rollback Strategy

Disable NetworkPolicy in the development environment Helm values and commit the configuration change.

Because automated pruning is disabled in the ArgoCD Application, disabling the Helm template alone will not automatically remove the existing NetworkPolicy.

After confirming the desired configuration, perform a controlled ArgoCD prune or explicitly delete the obsolete NetworkPolicy.

Validate application connectivity and ArgoCD synchronization after rollback
