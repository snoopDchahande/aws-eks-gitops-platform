
# Amazon ECR Lifecycle and Image Retention Policy

## 1. Objective

Implement a safer ECR image retention strategy using
Terraform to reduce unnecessary image accumulation
while retaining deployed and rollback application images.

## 2. Repository Configuration

| Parameter | Configuration |
|---|---|
| Repository | eks-gitops-app |
| Region | ap-south-1 |
| Tag Mutability | IMMUTABLE |
| Scan on Push | Enabled |
| Encryption | AES256 |
| Force Delete | False |
| Infrastructure Management | Terraform |

## 3. Previous Lifecycle Policy

The original lifecycle policy retained the latest
10 images regardless of their tag status.

```hcl
selection = {
  tagStatus   = "any"
  countType   = "imageCountMoreThan"
  countNumber = 10
}
```

### Identified Risks

- Older deployed images could become eligible for expiration.
- Images required for application rollback could expire.
- ECR lifecycle policies do not directly evaluate
  Kubernetes deployment requirements.
- OCI image indexes and child manifests require
  dependency-aware retention.

## 4. Image Inventory and Manifest Verification

The repository contained three related image entries
representing one application build.

| Image Type | Digest Prefix | Tag Status |
|---|---|---|
| OCI Image Index | 96988667 | Tagged |
| Linux AMD64 Manifest | a2d5d47 | Untagged |
| Attestation Manifest | 5e8c6ea | Untagged |

The OCI image index was retrieved using the ECR
BatchGetImage API.

Manifest inspection confirmed that both untagged
manifests were referenced by the tagged OCI image index.

Both running Kubernetes application pods reported
the expected OCI image index digest.

Untagged images are not necessarily unused images.

## 5. Improved Lifecycle Policy

The lifecycle policy is managed in:

terraform/ecr.tf

```hcl
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire eligible untagged images older than 7 days"

        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }

        action = {
          type = "expire"
        }
      }
    ]
  })
}
```

### Retention Strategy

- Retain SHA-tagged application images.
- Retain manifests referenced by retained image indexes.
- Expire eligible untagged images older than seven days.
- Avoid automatic expiration of tagged rollback images.

## 6. Lifecycle Policy Preview

The proposed lifecycle policy was evaluated using
the AWS ECR lifecycle policy preview API before
Terraform deployment.

### Observed Results

| Parameter | Result |
|---|---|
| Preview Status | COMPLETE |
| Expiring Image Count | 0 |
| Images Selected for Expiration | None |

Result: PASSED

## 7. Terraform Deployment

Terraform validation completed successfully.

The installed AWS provider required replacement
of the lifecycle policy resource.

Terraform plan:

- Resources to add: 1
- Resources to change: 0
- Resources to destroy: 1

Only aws_ecr_lifecycle_policy.app was replaced.

The ECR repository, EKS cluster, worker nodes
and other infrastructure resources were unchanged.

Terraform apply completed successfully.

## 8. Post-Deployment Validation

| Validation | Result |
|---|---|
| Updated AWS Lifecycle Policy | Verified |
| Existing Image Entries | 3 ACTIVE |
| Application Pods | 2/2 Running |
| Pod Restarts | 0 |
| ArgoCD Sync Status | Synced |
| ArgoCD Health Status | Healthy |
| Terraform Drift | No changes |

Temporary lifecycle preview and Terraform plan
files were removed after successful verification.

## 9. Validation Commands

```bash
terraform validate

terraform plan

aws ecr get-lifecycle-policy \
  --repository-name eks-gitops-app \
  --region ap-south-1 \
  --profile devops-new

aws ecr describe-images \
  --repository-name eks-gitops-app \
  --region ap-south-1 \
  --profile devops-new

kubectl get pods -n eks-gitops-dev

kubectl get application eks-gitops-app -n argocd
```

## 10. Limitations and Future Improvements

- Actual expiration of images older than seven days
  was not tested.
- The preview evaluated the current image inventory only.
- The inventory contained one tagged application build.
- Retention of multiple rollback versions was not
  practically tested.
- Tagged images can accumulate indefinitely.
- ECR lifecycle policies do not directly inspect
  Kubernetes deployment references.
- A deployment-aware cleanup mechanism should be
  implemented for long-term storage optimization.
- Actual scheduled evaluation of the newly created
  lifecycle policy was not verified.
- Lifecycle policy replacement temporarily removes
  the existing policy before creating the new policy.

## 11. Conclusion

Successfully implemented and validated a safer
Amazon ECR lifecycle policy using Terraform.

The policy avoids automatic expiration of tagged
application images and enables cleanup of eligible
untagged images older than seven days.

The existing image inventory and application health
were preserved during the policy replacement.
