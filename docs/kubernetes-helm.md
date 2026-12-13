# Kubernetes Deployment and Helm Package Management

## 1. Objective

Deploy a containerized Flask application on AWS EKS and manage its lifecycle using Helm.

## 2. Technologies Used

- AWS EKS
- Amazon ECR
- Kubernetes
- Helm v4
- Docker
- Flask
- Terraform

## 3. Kubernetes Implementation

- Dedicated namespace: `eks-gitops-dev`
- Application Deployment with two replicas
- ClusterIP Service
- ConfigMap for environment configuration
- RollingUpdate deployment strategy
- Liveness and readiness probes
- CPU and memory requests and limits
- Non-root container execution
- Disabled privilege escalation
- Dropped Linux capabilities

## 4. Application Configuration

| Parameter | Value |
|---|---|
| Application version | 1.0.3 |
| Environment | dev |
| Container port | 8080 |
| Service port | 80 |
| Replicas | 2 |
| CPU request | 100m |
| CPU limit | 500m |
| Memory request | 128Mi |
| Memory limit | 256Mi |
| Container user ID | 10001 |

## 5. Helm Implementation

Created a custom Helm Chart to manage Kubernetes resources through reusable templates and configurable values.

- Chart version: 0.1.0
- Application version: 1.0.3
- Release name: eks-gitops-app
- Parameterized ECR repository
- Configurable replica count
- Configurable resource requests and limits
- Configurable health probes
- Configurable container security context

Existing Kubernetes resources were adopted using the Helm `--take-ownership` option without observed Pod recreation.

## 6. Incident and Root Cause Analysis

### Incident

Helm upgrade failed while increasing application replicas from two to three.

### Error

Field ownership conflict with `kubectl-client-side-apply` on `.spec.replicas`.

### Root Cause

The application was initially deployed using kubectl client-side apply. After migration to Helm, both field managers retained ownership of the replicas field.

Helm server-side apply detected a conflict when attempting to modify the shared field.

### Troubleshooting

- Inspected Kubernetes managed fields.
- Identified conflicting field managers.
- Verified Helm conflict resolution options.
- Performed a server-side dry run.
- Reviewed the rendered manifests.

### Resolution

Executed the Helm upgrade using `--server-side=true` and `--force-conflicts`.

Verified that Helm owned the desired replicas field and that the application successfully scaled to three replicas.

## 7. Helm Release History

| Revision | Operation | Result |
|---|---|---|
| 1 | Initial installation | Successful |
| 2 | Upgrade | Failed due to field ownership conflict |
| 3 | Upgrade with conflict remediation | Successful |
| 4 | Rollback to revision 1 | Successful |

## 8. Testing and Validation

- Kubernetes client-side dry run: Passed
- Helm lint: Passed
- Helm template rendering: Passed
- Server-side validation: Passed
- Application deployment: Passed
- Helm ownership verification: Passed
- Helm upgrade: Passed
- Field ownership remediation: Passed
- Helm rollback: Passed
- Application endpoint testing: Passed

## 9. Final Application Status

- Two application Pods running
- Zero observed container restarts
- Application version 1.0.3
- Home endpoint responding successfully
- Health endpoint reporting healthy
- Readiness endpoint reporting ready

## 10. Lessons Learned

- Resource ownership and field ownership are different concepts.
- Helm rollback creates a new release revision.
- Server-side apply detects conflicting field ownership.
- Forced conflict resolution requires careful manifest review.
- Existing Kubernetes resources should not be independently managed by multiple deployment tools.

## 11. Limitations and Future Improvements

- Continuous traffic testing is required to establish zero-downtime behavior.
- Resource sizing requires load testing.
- HPA and Ingress templates require further customization and validation.
- Automated CI/CD using GitHub Actions.
- GitOps-based continuous delivery using Argo CD.
- Additional security hardening and observability.

The original Kubernetes manifests are retained for learning and reference. Helm is the current application management mechanism.