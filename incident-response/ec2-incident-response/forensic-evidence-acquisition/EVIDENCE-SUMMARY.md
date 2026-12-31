# EC2 Forensic Evidence Acquisition | Evidence Summary

**AWS incident response engineering | PB-02 | December 27, 2026**

This evidence summary documents the observed results of the EC2 forensic evidence acquisition and incident response workflow described in the [case study](CASE-STUDY.md) and [project README](README.md). The workflow was validated against a simulated security incident in an isolated personal AWS sandbox environment. A restricted simulation role deliberately launched an EC2 instance outside the approved Terraform provisioning process.

## Architecture and evidence lifecycle

![PB-02 architecture and evidence lifecycle](assets/PB02-L01-Architecture-and-Evidence-Lifecycle.png)

[View the scalable architecture diagram](assets/PB02-L01-Architecture-and-Evidence-Lifecycle.svg)

The architecture illustrates the relationship between centralized audit logging, evidence acquisition, investigation, EC2 containment, forensic preservation and controlled workload cleanup. The evidence and workload use separate Terraform state lifecycles. The evidence index below documents the observed results associated with these activities.

## Evidence handling and redaction

The 15 linked screenshots are sanitized copies of observations captured during the project. Original CloudTrail log files, configuration exports, full event identifiers, resource identifiers, forensic artifacts and checksum manifests remain private.

Opaque redactions and descriptive aliases identify related resources without disclosing actual values. In these screenshots, aliases are presentation annotations rather than executable AWS identifiers or original JSON/CSV records.

| Alias | Meaning |
|---|---|
| `ACCOUNT-TEST` | Isolated test AWS account |
| `ROLE-OPERATOR` | Authorized response operator role |
| `ROLE-SIMULATION` | Restricted simulation role |
| `INSTANCE-BASELINE` | Approved baseline EC2 instance |
| `INSTANCE-SUSPECT` | Simulated unauthorized EC2 instance |
| `AMI-APPROVED` | Source AMI used in the simulated launch requests |
| `SG-CONTAINMENT` | Dedicated containment security group |
| `AMI-FORENSIC` | Forensic AMI of the suspect instance |
| `SNAPSHOT-FORENSIC` | Associated forensic EBS snapshot |
| `VOLUME-SUSPECT` | Original suspect instance root volume |
| `EVENT-01` through `EVENT-07` | Sequential aliases for the seven events in the consolidated timeline |

## Evidence index

The table connects each selected capture to its security objective, observed result and interpretation. The objectives are organized retrospectively for clarity. They are not additional registered control identifiers or claims of formal compliance.

| Evidence | Security objective | Observed result and interpretation |
|---|---|---|
| [07: CloudTrail event discovery](assets/screenshots/PB02-L01-07-cloudtrail-runinstances-discovery.png) | Identify provisioning activity in the relevant investigation window. | Four `RunInstances` management events were visible in Event history. Event details were required to determine outcome and attribution. |
| [08: Denied launch](assets/screenshots/PB02-L01-08-runinstances-denied-first.png) | Distinguish denied and accepted API requests. | The first denied launch recorded `Client.UnauthorizedOperation`. The denial alone does not establish the precise policy condition responsible. |
| [10: Approved provisioning](assets/screenshots/PB02-L01-10-authorized-terraform-runinstances.png) | Establish the approved deployment baseline. | The selected event showed a Terraform AWS provider user agent. The approved deployment record and independent inventory established its authorized status. |
| [11: Simulated console launch](assets/screenshots/PB02-L01-11-unauthorized-console-runinstances.png) | Identify activity outside the approved provisioning process. | The selected event showed a browser user agent rather than Terraform. User-agent information alone is not sufficient to prove authorization or identity. |
| [12: IAM role attribution](assets/screenshots/PB02-L01-12-unauthorized-iam-role-attribution.png) | Attribute the simulated activity to an AWS session and role. | The event identified an assumed role and the simulation role as session issuer. Role attribution does not by itself establish a human identity or compromise. |
| [13: EC2 instance correlation](assets/screenshots/PB02-L01-13-unauthorized-instance-id-correlation.png) | Connect the launch event to the affected resource. | The successful request returned the suspect instance identifier in `responseElements`. The recorded initial state was pending. Independent inventory confirmed the instance subsequently existed. |
| [14: Evidence integrity](assets/screenshots/PB02-L01-14-cloudtrail-evidence-integrity.png) | Preserve and validate acquired audit logs. | The local SHA-256 manifest contained 51 entries and all checks passed. This capture establishes local byte-integrity verification against that manifest. |
| [16: Athena investigation](assets/screenshots/PB02-L01-16-athena-runinstances-investigation.png) | Reproduce findings using query-based analysis. | An Athena SQL query over the identified one-hour UTC window returned four launch events, including two denied attempts. The query reported 139.00 KB scanned. |
| [19: Containment applied](assets/screenshots/PB02-L01-19-ec2-containment-applied.png) | Reassign the intended target without terminating the baseline. | The suspect instance was associated with the dedicated containment security group while both instances remained running. |
| [20: Containment rules](assets/screenshots/PB02-L01-20-ec2-containment-rules-verification.png) | Verify containment configuration. | No inbound or outbound rules were displayed for the containment group. This verifies configuration, not measured network isolation or termination of existing connections. |
| [24: Forensic snapshot](assets/screenshots/PB02-L01-24-forensic-ebs-snapshot-verification.png) | Preserve disk evidence before destructive action. | The associated snapshot reached 100% and completed. Source volume size was 8 GiB. Snapshot completion does not establish examination, restore usability or filesystem consistency. |
| [25: Approved eradication](assets/screenshots/PB02-L01-25-unauthorized-ec2-terminated.png) | Remove the suspect resource after evidence preservation and approval. | The suspect instance was terminated while the legitimate baseline remained running. |
| [33: Timeline and integrity](assets/screenshots/PB02-L01-33-incident-timeline-evidence.png) | Reconstruct and preserve the incident chronology. | Seven UTC events were consolidated and both local response files passed SHA-256 verification. The CSV contained eight lines, including its header. |
| [34: Workload cleanup](assets/screenshots/PB02-L01-34-terraform-workload-cleanup-complete.png) | Remove disposable infrastructure using the separately approved workload plan. | Terraform reported zero added, zero changed and nine destroyed. A later attempt to reuse the saved plan was rejected as stale. The rejection is retained as observed evidence of the state-consistency safeguard. |
| [36: Forensic evidence retention](assets/screenshots/PB02-L01-36-post-cleanup-forensic-evidence-retention.png) | Confirm evidence survived workload destruction. | Read-only AWS CLI results showed the forensic AMI available with `Public: false`, its associated EBS snapshot completed, and the snapshot encrypted. |

## Reconstructed incident timeline

All event times below are UTC on December 27, 2026. The Event history console captures display local time (UTC-06:00) on December 26 for the initial launch sequence. These are different representations of the same events, not additional events.

| Time (UTC) | Event alias | API event | Actor role | Observed outcome |
|---|---|---|---|---|
| 03:06:50 | EVENT-01 | RunInstances | ROLE-OPERATOR | Approved Terraform baseline launch accepted |
| 03:41:22 | EVENT-02 | RunInstances | ROLE-SIMULATION | First attempt denied |
| 03:44:34 | EVENT-03 | RunInstances | ROLE-SIMULATION | Second attempt denied |
| 03:57:20 | EVENT-04 | RunInstances | ROLE-SIMULATION | Simulated unauthorized launch accepted |
| 16:22:01 | EVENT-05 | ModifyNetworkInterfaceAttribute | ROLE-OPERATOR | Containment change recorded without an API error |
| 16:50:19 | EVENT-06 | CreateImage | ROLE-OPERATOR | Forensic AMI creation requested without an API error |
| 18:40:50 | EVENT-07 | TerminateInstances | ROLE-OPERATOR | Approved suspect instance termination recorded without an API error |

The consolidated timeline is supported by evidence 07, 08, 10, 11, 12, 13, 16 and 33, together with the privately retained event records. It was finalized after the individual instance termination and before Terraform workload destruction. The improved runbook requires preliminary timeline review before destructive eradication, followed by reconciliation of response and verification events.

## Operational verification and scope

These historical sandbox results were also verified through read-only inventory, evidence round-trip checks and Terraform state reconciliation. Not every result is independently displayed in the selected screenshots.

| Measure | Verified sandbox result |
|---|---|
| Relevant launch events | 4 (2 accepted, 2 denied) |
| Original compressed CloudTrail objects retained | 51 |
| Evidence files verified against three retained SHA-256 manifests | 55 |
| Consolidated timeline events | 7 |
| Retained forensic artifacts | 1 private AMI and 1 encrypted EBS snapshot |
| Workload resources destroyed | 9 |
| Remaining managed workload resources in Terraform state | 0 |
| Managed forensics resources retained in Terraform state | 10 |

The initial evidence transfer omitted the CloudTrail checksum manifest. It was uploaded and independently verified later. All three evidence manifest sets were verified before the separately approved workload destruction. The corrected procedure requires uploading each corresponding manifest during acquisition and verifying downloaded evidence against the trusted local manifest before analysis.

Post-cleanup checks confirmed removal of the scoped instances and original root volumes, sandbox VPC and simulation IAM role. The evidence bucket, three manifests, original CloudTrail copies, Athena workgroup, Glue catalog, Terraform backend and authorized sandbox and log-archive access remained available. The private AMI and snapshot were independently checked before and after eradication. Retained evidence storage can incur ongoing charges.

## Historical source and export validation

The engineering source was reviewed and tested before portfolio export preparation. These are historical results for the reviewed source, not evidence that the controls are fully compliant. The isolated 33-file portfolio export was subsequently reviewed and recorded the same Terraform, TFLint, Checkov and Gitleaks outcomes. Those results predate this documentation amendment.

| Check | Historical result |
|---|---|
| Terraform format and validate | Both independent root modules passed |
| Terraform mocked plan tests | 4 passed, 0 failed |
| TFLint | Both roots passed |
| Checkov | 47 passed, 10 failed, 0 skipped. Findings and sandbox risk decisions are documented in the [scanner review](README.md#scanner-review-and-deferred-items) |
| Gitleaks | No leaks detected within the reviewed source, history and staged-content scan scopes |

The workload tests assessed isolation configuration and rejection of another operator. The forensics tests assessed preservation configuration and rejection of another operator. These mocked tests do not prove live AWS isolation, authorization enforcement or evidence immutability. The source review did not waive or suppress the Checkov failures.

## Assessment limitations

- A successful API operation does not itself prove organizational authorization or resource initialization.
- Both security groups had empty allow rules. The containment configuration was verified, but an incremental reduction in connectivity was not demonstrated.
- The no-reboot AMI acquisition preserves disk-based evidence, not volatile memory. Application consistency, disk-content hashing, forensic examination, restore testing and production recovery were outside the completed scope.
- Local and downloaded-file SHA-256 checks demonstrate byte integrity against the retained manifests at the time of verification. CloudTrail signed digest-chain validation, complete chain-of-custody assurance and immutable storage were not established.
- Automated detection and remediation, launch template remediation and Auto Scaling instance refresh remain potential future engineering enhancements beyond the completed manual response workflow.

The incident evidence SHA-256 manifests are used to verify original evidence integrity. Portfolio publication-copy checksums serve a separate purpose and are not incident evidence custody records.

Project contribution and attribution are documented in the [case study](CASE-STUDY.md#project-contribution-and-attribution). The selected screenshots are secondary presentation artifacts. The private source evidence and the associated custody records remain authoritative for the observed results.
