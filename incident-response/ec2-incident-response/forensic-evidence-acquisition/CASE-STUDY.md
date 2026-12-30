# EC2 Forensic Evidence Acquisition

**AWS Security Automation & Continuous Compliance Platform | PB-02 Practice Lab 1**

This personal lab demonstrates a guided evidence-first investigation of an EC2 instance created outside an approved infrastructure-as-code workflow. The instance was deliberately deployed by a restricted simulation role in an isolated AWS test environment. It was not a production security incident.

The [evidence summary](EVIDENCE-SUMMARY.md) presents selected, sanitized
publication copies of screenshots from the completed exercise. The
[implementation guide](README.md) documents the Terraform roots,
external prerequisites and procedural safeguards.

## Objectives

- Distinguish approved provisioning from a simulated unauthorized deployment using audit records and actual resource inventory.
- Collect scoped original CloudTrail logs, preserve byte integrity and reproduce findings with two analytical methods.
- Preserve configuration and disk evidence before removing the suspect resource.
- Verify that disposable infrastructure can be removed without deleting investigation resources or retained evidence.

## Lab architecture

![PB-02 Practice Lab 1 architecture and evidence lifecycle](assets/PB02-L01-Architecture-and-Evidence-Lifecycle.png)

The architecture illustrates the isolated EC2 workload,
centralized CloudTrail logging, forensic investigation
environment, evidence preservation and workload cleanup
boundaries.

[View the scalable architecture diagram](assets/PB02-L01-Architecture-and-Evidence-Lifecycle.svg)

## Architecture

```mermaid
flowchart LR
  O["Authorized lab operator"] -->|"1. Terraform / simulated console launch"| W["Isolated test EC2 workloads"]
  W -->|"2. API audit events via CloudTrail"| L["Central log archive"]
  L -->|"3. Scoped acquisition"| P["Local private analysis"]
  P -->|"4. Original log copies and manifests"| E["Protected evidence bucket"]
  E -->|"5. Query with Glue and Athena"| A["Investigation results"]
  O -->|"6. Approved target reassignment"| W
  W -->|"7. Image and snapshot"| F["Retained forensic artifacts"]
  O -->|"8. Reviewed workload cleanup"| W
  S["Separate Terraform state lifecycles"] -. "workload and investigation" .-> W
  S -.-> E
```

The diagram represents the exercise's architecture and sequence. The evidence and workload configuration use separate state lifecycles; the backend and evidence bucket are distinct.

## Threat-informed approach

The risk scenarios below are a retrospective analysis of the lab design. Unauthorized provisioning is a potential abuse of valid cloud permissions. MITRE ATT&CK [T1578.002, Create Cloud Instance](https://attack.mitre.org/techniques/T1578/002/) provides a relevant hypothetical attack analogue. The lab does not demonstrate actual adversarial access.

| Security requirement | Control implementation | Scoped validation |
|---|---|---|
| Detect and attribute deployment outside the approved process | CloudTrail, scoped simulation role, approved baseline | Four API events correlated across local and SQL analysis; two denied and two accepted |
| Preserve audit evidence | Separate evidence repository, original compressed copies and SHA-256 manifests | 51 original logs retained; 55 evidence files verified across all collected categories |
| Target only the suspect resource | Approved dedicated containment security group association | Target reassigned; legitimate instance kept its group. Actual network reduction was not demonstrated |
| Preserve disk evidence before eradication | Private AMI with associated encrypted EBS snapshot, source provenance | Both available/completed before termination and retained after cleanup |
| Prevent accidental evidence destruction during workload cleanup | Separate Terraform states and human-reviewed destroy plan | Nine workload resources destroyed, investigation environment retained |

These results establish bounded lab observations. They are not a formal control certification.

## Investigation and response workflow

1. Confirm scoped AWS account and identity, approved baseline and logging.
2. Review CloudTrail API events and compare role/session issuer, client, request outcome and returned instance IDs.
3. Acquire scoped compressed audit logs from the centralized archive. Validate compression and preserve checksums and copies in a separate evidence location.
4. Analyze the same records locally using jq and in Athena using an existing Glue table.
5. Export pre-containment EC2 and EBS metadata. Verify the target and reassignment outcomes.
6. After human approval, acquire a forensic AMI without requesting a reboot. Validate associated snapshot, provenance, privacy and availability before destructive action.
7. Terminate the simulated unauthorized instance only after explicit approval. Independently validate removal and evidence retention.
8. Complete response chronology and retained evidence verification. Review and apply the separately approved workload Terraform destroy plan.
9. Independently reconcile named AWS resources, both Terraform states, retained evidence and current authorized access.

The formal timeline was reconstructed after eradication in this exercise. The revised runbook requires timeline review before destructive eradication, subject to approved emergency response procedures. The initial S3 upload lacked its CloudTrail checksum manifest. It was uploaded and independently verified later. The corrected workflow requires manifest upload and round-trip validation before Athena analysis.

## Observed results

| Metric | Lab outcome |
|---|---:|
| Relevant launch events | 4 |
| Accepted launches | 2 |
| Denied attempts | 2 |
| Compressed CloudTrail objects preserved | 51 |
| Evidence files checked against three retained SHA-256 manifests | 55 |
| Consolidated timeline events | 7 |
| Forensic AMI / EBS snapshot | 1 / 1 |
| Terraform workload resources removed | 9 |
| Managed investigation resources retained in state | 10 |

The two Athena queries yielded four event rows and two accepted launch rows respectively. The workload apply completed with nine destroyed, zero added and zero changed. A repeated attempt against the original saved plan was rejected as stale. Subsequent read-only inventory showed the named workload resources removed, forensic artifacts preserved, workgroup enabled and the Glue table still pointing to retained CloudTrail evidence.

## Historical implementation validation

The following checks were recorded during the original lab source review.
They describe that reviewed implementation, not a fresh test of the public
export.

| Check | Recorded result |
|---|---|
| Terraform formatting and validation | Passed |
| Mocked Terraform security tests | 4 passed, 0 failed across the two roots |
| TFLint | Passed in both roots |
| Checkov | 47 passed, 10 failed, 0 skipped |
| Gitleaks | No findings within the reviewed scan scope |

The Checkov findings remain documented as lab decisions and residual
risks in the [implementation guide](README.md#scanner-review-and-deferred-items).
They are not suppressed or treated as passing checks. The scoped checks
do not constitute certification or a comprehensive security assessment.

## Limitations and lessons learned

- A successful API request is distinct from organizationally authorized provisioning and successful instance initialization.
- Identical empty allow rules on both security groups preclude a claim of demonstrated incremental network isolation.
- An AMI captures disk-based state, not volatile memory. The no-reboot acquisition may not guarantee application or filesystem consistency. Disk-content hashing, examination and restore testing were not performed.
- SHA-256 checks of copied evidence demonstrate byte integrity against retained manifests at the time of verification. They do not validate the AWS-signed CloudTrail digest chain, establish full custody or prove immutability.
- No automatic detection/response pipeline, real adversarial activity, production recovery or organization-wide compliance assessment was demonstrated.
- Retained S3 and snapshot storage can incur ongoing charges. The preliminary account-level cost view was inexpensive but does not establish a final lab-only cost.
- Launch template hardening and Auto Scaling replacement validation are possible future practice objectives and were not part of this exercise.

## Tools and reproduction context

AWS CLI, EC2, EBS, IAM, CloudTrail, S3, Athena, Glue, Terraform, Git Bash, jq and SHA-256. Workload and forensics root modules are kept separate. The exported roots retain their relative structure, example inputs and provider lockfiles. Live reproduction requires an independently authorized isolated Test account, separately authorized access to a centralized CloudTrail log archive, a dedicated remote state backend and locally supplied private variables. These dependencies and the original environment are not included. For prerequisites, local mocked validation and operational safeguards, refer to the [lab implementation guide](README.md). No live deployment is needed to review this case study.

The source work was performed with instructor/Codex assistance and guided manual execution. Original evidence, private operational runbook and study walkthrough are kept outside the public documentation. Only reviewed, sanitized artifacts may accompany this case study.

## Technical references

- [AWS CloudTrail log records](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/cloudtrail-log-file-examples.html)
- [AWS CloudTrail log file integrity validation](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/cloudtrail-log-file-validation-intro.html)
- [Query CloudTrail logs using Athena](https://docs.aws.amazon.com/athena/latest/ug/cloudtrail-logs.html)
- [Terraform plan](https://developer.hashicorp.com/terraform/cli/commands/plan)
- [MITRE ATT&CK T1578.002](https://attack.mitre.org/techniques/T1578/002/)
