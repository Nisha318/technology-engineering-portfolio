# EC2 Forensic Evidence Acquisition

**AWS incident response engineering | PB-02**

This project demonstrates an evidence-driven AWS incident response workflow using cloud-native forensic investigation, containment, evidence preservation and controlled resource removal. The implementation was validated in an isolated personal AWS sandbox environment using a simulated security incident.

An EC2 instance was deliberately launched outside the approved Terraform provisioning process. The response correlated CloudTrail activity, preserved audit and disk evidence, applied a targeted containment configuration change and removed disposable infrastructure while retaining forensic artifacts.

## Security objectives

- Attribute simulated unauthorized provisioning using audit records, IAM session context and resource inventory.
- Preserve original audit logs, configuration records and disk artifacts before destructive action.
- Verify the integrity of acquired file evidence using SHA-256.
- Maintain separate workload and investigation lifecycles to prevent evidence loss during cleanup.

## Architecture

![EC2 forensic evidence acquisition architecture and evidence lifecycle](assets/PB02-L01-Architecture-and-Evidence-Lifecycle.png)

[View the scalable architecture diagram](assets/PB02-L01-Architecture-and-Evidence-Lifecycle.svg)

The architecture separates an isolated EC2 workload from the forensic investigation environment. Centralized CloudTrail records are acquired from an existing log archive into protected evidence storage. Local jq analysis and Athena SQL provide complementary investigative methods, with Glue supplying the query catalog.

Separate Terraform roots and remote state keys maintain independent workload and investigation lifecycles. The Terraform backend is distinct from the evidence bucket.

## Technologies and engineering implementation

| Technology | Engineering function |
|---|---|
| EC2, IAM, VPC and EBS | Isolated baseline, restricted simulation role, containment configuration and disk acquisition |
| AWS CloudTrail | Audit event discovery, role attribution and instance correlation |
| Amazon S3 | Versioned evidence retention and separate remote Terraform state |
| AWS Glue and Amazon Athena | Catalog and SQL-based analysis of acquired audit logs |
| Terraform | Infrastructure provisioning, lifecycle separation and mocked security tests |
| AWS CLI, Bash, jq and SHA-256 | Resource verification, local analysis and file integrity checks |

Key implementation decisions include private EC2 networking, IMDSv2, encrypted EBS storage, scoped IAM permissions and separate security groups for the baseline and containment configuration. The evidence bucket uses encryption, versioning, public access blocks and explicit deletion safeguards for original evidence and manifests. These safeguards do not establish immutable storage.

Athena query results have a separate lifecycle from retained evidence. A query scan cutoff limits data scanned per query, but does not impose a hard spending cap.

## Incident response methodology

1. Establish the approved deployment baseline and correlate the simulated unauthorized activity with CloudTrail and actual resource inventory.
2. Acquire and verify scoped audit evidence, analyze the records locally and in Athena, and preserve pre-containment configuration.
3. Verify the intended target, record the containment configuration change and acquire a private forensic AMI with its associated EBS snapshot.
4. Verify forensic artifacts before authorized termination and confirm retained evidence after workload cleanup.

The [case study](CASE-STUDY.md) documents the investigation, engineering decisions, observed deviations and subsequent procedural improvements.

## Verified outcomes

| Measure | Observed result |
|---|---|
| Relevant EC2 launch events | 4 (2 accepted, 2 denied) |
| Original compressed CloudTrail objects retained | 51 |
| Evidence files checked against retained SHA-256 manifests | 55 |
| Events in the reconstructed incident timeline | 7 |
| Retained forensic artifacts | 1 private AMI and 1 associated encrypted EBS snapshot |
| Disposable Terraform workload resources removed | 9 |
| Managed investigation resources retained in Terraform state | 10 |

The [evidence summary](EVIDENCE-SUMMARY.md) provides selected sanitized screenshots, the event chronology and the limits of the observed results. Original evidence, forensic artifacts and private records are not distributed.

## Testing and validation

The previously reviewed engineering source and isolated portfolio export recorded the following results. These are historical results for those reviewed snapshots, not a fresh validation of this documentation amendment.

| Check | Recorded result |
|---|---|
| Terraform formatting and configuration validation | Passed in both roots |
| Mocked Terraform plan tests | 4 passed, 0 failed |
| TFLint | Passed in both roots |
| Checkov | 47 passed, 10 failed, 0 skipped |
| Gitleaks | No findings within the reviewed scan scopes |

The mocked tests assess configuration assertions for workload isolation, evidence preservation and rejection of an unexpected operator. They do not demonstrate live IAM enforcement, network isolation or immutable evidence storage.

## Security limitations and residual risks

- Both security groups had empty allow rules. The targeted reassignment was verified, but incremental traffic reduction was not demonstrated.
- The no-reboot AMI acquisition preserves disk-based evidence, not volatile memory. Disk-content hashing, examination, restore testing and application consistency were not established.
- SHA-256 verification establishes file integrity against retained manifests at the time of verification. It does not validate the AWS-signed CloudTrail digest chain or establish complete chain of custody.
- Production recovery and organization-wide control effectiveness were outside the validation scope.
- Retained S3 and snapshot storage can incur ongoing charges. A final project-only cost was not established.

### Scanner review and deferred items

The ten Checkov findings remain unresolved. The design decisions below explain the scoped configuration and its residual risks. No findings were suppressed or reclassified as passes.

| Checkov IDs | Design decision and residual risk |
|---|---|
| CKV_AWS_126, CKV2_AWS_41 | Basic EC2 monitoring and no instance role. No host management channel or one-minute instance metrics. |
| CKV2_AWS_5 | A dedicated containment security group was intentionally provisioned without an initial resource association to support on-demand incident response. Its subsequent association with the suspect EC2 instance was verified. |
| CKV2_AWS_12 | Dedicated security groups were used for project resources. The automatically created VPC default security group was unused and its rules were unmanaged. Explicit restriction of the default security group remains a deferred defense-in-depth enhancement. |
| CKV2_AWS_11, CKV_AWS_18, CKV2_AWS_62 | No VPC flow logs, S3 server access logs or bucket notifications. Management events do not establish network or object-level visibility. |
| CKV_AWS_144, CKV_AWS_145 | Single-region design and SSE-S3. No regional replica or customer-managed key controls. |
| CKV_AWS_300 | Only incomplete results uploads are aborted automatically after one day. Failed evidence uploads require separate storage and retention review. |

## Repository structure

| Path | Purpose |
|---|---|
| `workload/` | Isolated EC2 workload root, provider lockfile, example inputs and mocked tests |
| `forensics/` | Evidence storage and investigation root, provider lockfile, example inputs and mocked tests |
| `lab.tfbackend.example` | Placeholder-only backend configuration |
| `assets/` | Architecture diagrams and sanitized evidence screenshots |
| [CASE-STUDY.md](CASE-STUDY.md) | Technical investigation, decisions and outcomes |
| [EVIDENCE-SUMMARY.md](EVIDENCE-SUMMARY.md) | Evidence index, timeline and assessment limitations |

## Reproduction requirements

No live deployment is needed to review this project. The two Terraform roots include example inputs and provider lockfiles. Terraform 1.10 through 1.x and the locked AWS 6.x provider selections are required.

For offline configuration review, use a disposable local copy without AWS credentials. Review the test definitions before running the mocked, plan-only tests. Backend initialization must remain disabled. The following commands are for optional local review, not a requirement to repeat historical validations.

```bash
terraform fmt -check -recursive
for root in forensics workload; do
  terraform -chdir="$root" init -backend=false -lockfile=readonly
  terraform -chdir="$root" validate
  terraform -chdir="$root" test
  (cd "$root" && tflint)
done
```

Provider initialization may require network access to obtain the locked provider. The historical export review used an existing local provider installation, and fresh registry signature verification was not demonstrated.

Live reproduction is a separate, authorized engineering activity requiring:

- An isolated AWS test account, scoped temporary credentials and an independently verified account, Region and operator role. The exported roots target `us-east-1` and expect a compatible locally configured operator profile (`test-admin` in the exported configuration).
- An existing centralized CloudTrail log archive with separately authorized access to scoped logs.
- A dedicated, encrypted, versioned S3 state backend with TLS enforcement, public access blocked, state locking and independent state keys. Keep the backend and private inputs separate from the evidence store and Git.
- An approved regional Amazon Linux 2023 AMI, unique resource names and locally supplied private variables. Never adopt unrelated resources or use another operator's credentials or evidence.
- Reviewed plans and current cost estimates. Use a workload-only destroy plan if cleanup is separately authorized. Verify scoped resources after changes, preserve evidence before destructive action and verify retention after workload-only cleanup. Keep original evidence and its manifests separate from disposable query results.

The shared platform, account configuration, state bootstrap, original evidence and private operational procedures are not included. Do not deploy or initiate cleanup solely to review the portfolio.

## Supporting documentation

- [Technical case study](CASE-STUDY.md): architecture, threat-informed analysis, investigation, response decisions and engineering outcomes.
- [Evidence summary](EVIDENCE-SUMMARY.md): sanitized evidence, chronology, verification scope and limitations.

Project implementation and manual execution were conducted with instructor and Codex assistance.

## Future engineering enhancements

Potential extensions include EC2 launch template hardening, AMI provenance checks, Auto Scaling instance refresh and rollback validation, and automated detection and remediation. These capabilities are proposed enhancements beyond the validated manual response workflow. They require separate design, threat modeling, cost assessment and authorization. A forensic AMI is not a trusted recovery image.
