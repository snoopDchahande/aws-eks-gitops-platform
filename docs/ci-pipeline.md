# Automated CI Pipeline

## 1. Overview

This project implements a secure Continuous Integration
pipeline using GitHub Actions, Docker, Trivy, AWS IAM OIDC,
and Amazon Elastic Container Registry (ECR).

The pipeline automatically tests, builds, scans, validates,
and publishes container images to Amazon ECR.

## 2. Pipeline Objectives

- Automate application testing.
- Build container images consistently.
- Detect known security vulnerabilities.
- Prevent vulnerable images from being published.
- Eliminate long-lived AWS access keys.
- Publish immutable container images.
- Verify published image identity.
- Prevent duplicate image publishing.

## 3. Pipeline Architecture

GitHub Push / Pull Request
    |
    v
Application Testing
    |
    v
Docker Image Build
    |
    v
Docker Image Artifact
    |
    v
Trivy Vulnerability Scanning
    |
    v
Security Quality Gate
    |
    v
Main Branch Push Only
    |
    v
Runtime Smoke Testing
    |
    v
AWS OIDC Authentication
    |
    v
Amazon ECR Authentication
    |
    v
Immutable Tag Validation
    |
    v
Docker Image Publishing
    |
    v
Published Image Verification
    |
    v
ECR Logout

## 4. Technology Stack

| Technology | Purpose |
|---|---|
| GitHub Actions | CI automation |
| Python | Application runtime |
| Flask | Application framework |
| Pytest | Automated unit testing |
| Docker | Container image creation |
| Trivy | Vulnerability scanning |
| AWS IAM | Access management |
| GitHub OIDC | Temporary AWS authentication |
| Amazon ECR | Container image registry |
| Terraform | Infrastructure provisioning |
| GitHub CLI | Workflow monitoring and troubleshooting |

## 5. Workflow Triggers

The workflow supports:

- Push events on the main branch.
- Pull requests targeting the main branch.
- Manual workflow dispatch.

AWS authentication and ECR publishing are restricted
to push events on the main branch.

Pull request workflows perform testing, building,
and vulnerability scanning without AWS publishing access.

## 6. Application Testing

The application uses Pytest for automated testing.

Eight automated tests validate:

- Home endpoint response status.
- Application welcome message.
- Hostname information.
- Application version.
- Application environment.
- Health endpoint.
- Readiness endpoint.
- Invalid endpoint handling.

Test results are uploaded as a JUnit XML artifact.

## 7. Docker Image Build

The pipeline builds a Linux AMD64 container image.

Container configuration includes:

- Python Alpine base image.
- Gunicorn application server.
- Non-root user with UID 10001.
- Application port 8080.
- Git commit SHA-based image tagging.

The image is exported as a TAR artifact and reused
by subsequent scanning and publishing jobs.

The publishing job does not rebuild the image.

## 8. Vulnerability Scanning

Trivy scans operating system and application dependencies.

Scanner version: v0.77.0

The pipeline generates a JSON vulnerability report
covering all vulnerability severity levels.

A security quality gate blocks publishing when
HIGH or CRITICAL vulnerabilities are detected.

Unfixed vulnerabilities are not excluded from the gate.

The tested image passed the HIGH and CRITICAL
vulnerability quality gate.

## 9. Runtime Smoke Testing

The scanned Docker image is loaded and started
on the GitHub Actions runner.

The smoke test validates:

- Application startup.
- Home endpoint accessibility.
- Health endpoint accessibility.
- Readiness endpoint accessibility.
- Non-root execution using UID 10001.

The container is exposed only on the runner's
loopback interface.

Bounded readiness polling handles application
startup delays and temporary connection failures.

Container state inspection provides additional
diagnostics when startup fails.

Temporary containers are removed after testing.

## 10. AWS OIDC Authentication

GitHub Actions authenticates to AWS using
OpenID Connect and AWS Security Token Service.

Authentication flow:

GitHub Actions
    |
    v
GitHub OIDC Token
    |
    v
AWS IAM OIDC Provider
    |
    v
AWS STS AssumeRoleWithWebIdentity
    |
    v
Temporary AWS Credentials

No long-lived AWS access keys are stored in GitHub.

The IAM role trust policy restricts access using
the expected audience and exact repository
and main branch subject.

The publishing role uses repository-scoped
ECR permissions, with registry authentication
permission granted separately.

## 11. Amazon ECR Configuration

Repository: eks-gitops-app

Configuration:

- Immutable image tags.
- Encryption at rest using AES256.
- Image scanning on push.
- Lifecycle policy for image retention.

The ECR registry address is dynamically generated
using the authenticated AWS account ID and region.

## 12. Image Tagging Strategy

Docker images use the full Git commit SHA as their tag.

Benefits:

- Source code traceability.
- Deployment version identification.
- Improved troubleshooting.
- Protection against tag overwrites.
- Support for version-based rollback.

Registry image digests are retrieved and verified
after publishing.

## 13. Idempotent Image Publishing

Before publishing, the pipeline checks whether
the image tag already exists in ECR.

| Condition | Pipeline Action |
|---|---|
| Image tag does not exist | Publish image |
| Existing image ID matches | Skip publishing |
| Existing image ID differs | Fail pipeline |
| Unexpected AWS API error | Fail pipeline |

The published image is pulled using its registry
digest and its configuration ID is compared
against the scanned local image.

## 14. Artifact Management

| Artifact | Retention |
|---|---|
| Application test report | 7 days |
| Docker image artifact | 1 day |
| Trivy vulnerability report | 7 days |

Artifact digest validation is enabled when
downloading the Docker image.

## 15. Troubleshooting and Lessons Learned

### Issue 1: AWS OIDC Authentication Failure

Error:

Not authorized to perform sts:AssumeRoleWithWebIdentity

Root cause:

The IAM trust policy subject did not match the
actual GitHub OIDC token subject containing
immutable repository and owner identifiers.

Resolution:

- Inspected selected OIDC token claims.
- Updated the IAM trust policy using Terraform.
- Preserved exact subject matching.
- Removed temporary diagnostic code.

Result:

AWS OIDC authentication succeeded without
introducing long-lived AWS credentials.

### Issue 2: Application Smoke Test Failure

Error:

curl: (56) Recv failure: Connection reset by peer

Likely cause:

The application was not ready to accept requests
immediately after container startup.

Resolution:

- Implemented bounded readiness polling.
- Added container running-state validation.
- Added connection and request timeouts.
- Improved failure diagnostics.

Result:

The subsequent complete CI workflow succeeded.

### Issue 3: Duplicate Image Publishing

Risk:

Re-running a publishing job could attempt to
overwrite an immutable ECR image tag.

Resolution:

- Check whether the image tag already exists.
- Compare local and remote image IDs.
- Skip publishing when image IDs match.
- Fail when conflicting image content is detected.

Result:

Duplicate publishing was skipped successfully,
and the original ECR image digest remained unchanged.

## 16. Validation Results

| Test | Result |
|---|---|
| Application unit tests | 8 passed |
| Docker image build | Passed |
| HIGH/CRITICAL vulnerability gate | Passed |
| Runtime smoke testing | Passed |
| Non-root user validation | Passed |
| AWS OIDC authentication | Passed |
| ECR authentication | Passed |
| Initial image publishing | Passed |
| Published image identity verification | Passed |
| Duplicate publishing prevention | Passed |
| Before and after digest comparison | Passed |

Successful workflow run: 12

Workflow run ID: 50661932333

Validated source commit:

e5b29e89f3350ea94ac1ad3e096030c9ee925a99

Published OCI image index digest:

sha256:6fd8e03de2018b9a0ef7b2930a74584183663dffe5b00657ec45fe2459946558

## 17. Security Controls

- Non-root container execution.
- Automated vulnerability scanning.
- HIGH and CRITICAL vulnerability quality gate.
- Temporary AWS credentials through OIDC.
- Restricted IAM trust policy.
- Repository-scoped ECR permissions.
- Immutable image tags.
- Artifact integrity validation.
- Published image identity verification.
- Docker registry logout.
- GitHub Actions pinned to commit SHAs.

## 18. Known Limitations and Future Improvements

- Mutable base image and dependency resolution
  can affect build reproducibility.
- Concurrent publishing conflicts require
  additional testing.
- Expired artifact recovery is not automated.
- Negative security quality gate testing is pending.
- Alpine EOL detection warning requires investigation.
- Smoke tests do not perform load testing or
  full response-content validation.
- Image signing and SBOM generation are pending.
- Image retention policies require additional
  deployment-aware protection.
- Independent confirmation of upstream job reuse
  during the publishing rerun is pending.

## 19. Conclusion

The project implements an automated CI pipeline
that tests, builds, scans, validates, and publishes
container images to Amazon ECR.

The pipeline demonstrates passwordless AWS
authentication, vulnerability quality gates,
immutable image publishing, runtime validation,
and duplicate publishing prevention.

Continuous Delivery will be implemented separately
using ArgoCD and GitOps.
