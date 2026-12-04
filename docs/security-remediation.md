
# Container Security Remediation

## Objective

Identify and remediate container image vulnerabilities
before deploying the application to AWS EKS.

## Tools Used

- Docker
- Amazon ECR
- ECR Vulnerability Scanning
- Alpine Package Manager (APK)
- AWS CLI

## Vulnerability Scan Results

| Version | Base Image | Critical | High | Total |
|---------|------------|----------|------|-------|
| 1.0.0 | Debian Trixie | 0 | 4 | 9 |
| 1.0.1 | Debian Bookworm | 0 | 15 | 43 |
| 1.0.2 | Alpine | 1 | 19 | 29 |
| 1.0.3 | Upgraded Alpine | 0 | 0 | 0 |

## Remediation Actions

- Evaluated multiple Docker base images.
- Identified vulnerable operating system packages.
- Checked security patch availability.
- Upgraded packages using apk upgrade --no-cache.
- Upgraded zlib from 1.3.2-r1 to 1.4-r0.
- Configured non-root execution with UID 10001.
- Rebuilt and tested the containerized application.
- Pushed the updated image to Amazon ECR.
- Verified vulnerability scan results.

## Final Validation

- Application endpoint: Passed
- Health endpoint: Passed
- Readiness endpoint: Passed
- Non-root execution: Passed
- ECR scan status: COMPLETE
- Reported vulnerabilities: 0

## Selected Image

eks-gitops-app:1.0.3

## Limitations

Zero reported vulnerabilities do not guarantee complete
container security.

Additional dependency and application security scanning
will be implemented in future phases.

The base image tag and package upgrades are not fully
pinned, so future builds may produce different results.
