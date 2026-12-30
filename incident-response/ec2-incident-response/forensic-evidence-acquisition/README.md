# EC2 Forensic Evidence Acquisition

**PB-02 Practice Lab 1 | AWS Security Automation & Continuous Compliance**

For the completed investigation, observed results, validation
evidence, and lessons learned, see the
[PB-02 Practice Lab 1 Case Study](CASE-STUDY.md).
The [evidence summary](EVIDENCE-SUMMARY.md) provides reviewed, sanitized
screenshots and explains their scope and limitations. Original forensic
evidence and private study materials are intentionally excluded.

This is a curated snapshot of a completed, guided personal lab. It is not
a production incident or an automated response system. The implementation
is provided for technical review and separately authorized reproduction.
Reading the documentation, reviewing evidence and running the mocked tests
do not require recreating the historical incident. Do not deploy resources,
change identities, access retained evidence or execute cleanup commands
solely to review this portfolio.

## Repository layout

| Path | Purpose |
|---|---|
| `CASE-STUDY.md` | Observed investigation outcomes and limitations |
| `EVIDENCE-SUMMARY.md` | Sanitized evidence index and interpretation |
| `assets/` | Architecture diagram and approved publication-copy screenshots |
| `forensics/` | Evidence storage and investigation Terraform root, with mocked tests |
| `workload/` | Isolated EC2 workload Terraform root, with mocked tests |
| `lab.tfbackend.example` | Placeholder-only remote backend configuration |

The separate roots include provider lockfiles and example inputs. The
shared enterprise platform, state bootstrap, account configuration,
credentials and original evidence are not distributed with this snapshot.
A reader must supply their own authorized environment and private inputs
for any live reproduction.

## Environment and backend boundaries

Run from the directory containing this guide in Git Bash. This is an
isolated Test-only exercise in `us-east-1`. One manually created S3 state bucket serves both roots.
Keep it separate from the evidence bucket and the enterprise bootstrap.
Use the default workspace only.

| Root | S3 key |
|---|---|
| workload | `test/labs/pb-02/workload/terraform.tfstate` |
| forensics | `test/labs/pb-02/forensics/terraform.tfstate` |

Each root uses SSE-S3 and a native lock at its key plus `.tflock`.
Use existing Test IAM permissions. Terraform needs bucket listing, read
and write on both state and lock keys, and delete only on lock keys.
The TLS policy grants no access. Other authorized Test administrators
may access state. Keep state versions through final retirement.

## Architecture overview

![PB-02 lab architecture](assets/PB02-L01-Architecture-and-Evidence-Lifecycle.png)

[View the scalable architecture diagram](assets/PB02-L01-Architecture-and-Evidence-Lifecycle.svg)

## One-time bucket setup after separate approval

1. Verify the temporary `test-admin` session against the independently
   confirmed Test ID and role, and explicitly target `us-east-1`. Use a
   fresh approved bucket name. Stop on an existing name, access denial or
   uncertain ownership. Never retry creation against an existing bucket.
2. Create one general purpose bucket with BucketOwnerEnforced (ACLs off).
   Enable all four public access blocks, default SSE-S3 (`AES256`) and
   versioning. Apply this single deny policy after substituting the bucket
   name in both ARNs.

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "DenyInsecureTransport",
    "Effect": "Deny",
    "Principal": "*",
    "Action": "s3:*",
    "Resource": ["arn:aws:s3:::<bucket>", "arn:aws:s3:::<bucket>/*"],
    "Condition": {"Bool": {"aws:SecureTransport": "false"}}
  }]
}
```

3. Read back the region, owner, public blocks, ownership controls,
   encryption, versioning and policy. Use the trusted ID as expected bucket
   owner on supported CLI calls. Wait 15 minutes after first enabling
   versioning before writing. Stop on partial failure and preserve the
   bucket for review. No automated deletion or migration.
4. Confirm no prior local state or unexpected remote objects for either
   root. If state exists, stop and reconcile before initialization.
   Preserve versions on failure. For recovery, pause writers, compare
   lineage and serial with actual resources and obtain approval before
   restoring a known-good version or clearing a verified stale lock.

## Preconditions

For live reproduction only, provide an independently authorized isolated
AWS Test account, an existing centralized CloudTrail log archive and
separately authorized access to retrieve scoped logs. Those external
dependencies are not deployed by these Terraform roots. The historical
profile alias `test-admin` is used by the implementation guide. Configure
an equivalent local profile matching the provider and backend settings,
and use a separate authorized archive session for acquisition. Never
use another operator’s credentials or evidence. Keep all real account
identifiers, backend settings and investigation inputs outside Git.

- Use Terraform 1.10 through 1.x and the checked-in AWS 6.x lock selections.
  Use temporary Identity Center credentials for `test-admin`. Remove shell
  credential and endpoint overrides. Confirm the Test account number and the
  full IAM role ARN including path against independent trusted inventory.
  The provider allowlist and role checks reject mismatches.
- Set `PRIVATE` to an access-restricted unsynced directory outside Git and
  OneDrive using an absolute path with forward slashes. Keep private inputs,
  Terraform metadata and saved plans there. Plans can contain state data.
  Copy `lab.tfbackend.example` to `$PRIVATE/lab.tfbackend` and replace both
  placeholders. Set `allowed_account_ids` to exactly the independently
  verified Test ID. Terraform initializes its backend before provider
  variables are available. Always pass this file during backend setup.
- Create private `workload` and `forensics` subdirectories.
- Copy each root's example into its private subdirectory as `lab.tfvars`.
  Fill in the same trusted account and operator role, an approved regional
  Amazon AL2023 x86_64 AMI ID and a fresh random bucket name. Keep the AMI
  fixed. Verify bucket name availability, Glue database and Athena workgroup
  names before creation. Never adopt existing resources.
- Deployment needs EC2 networking and instance management, role lookup and
  management of the new simulation role and inline policy, S3 bucket controls,
  Athena workgroup, DescribeKey on the AWS-managed EBS key and Glue catalog access. Review SCPs and Lake Formation
  restrictions. No instance profile or PassRole grant is required.

## Validate and plan

For source review, use a disposable local copy. Do not initialize the
remote backend or provide real account credentials when running the
mocked tests. Provider initialization may require a network connection
to download the locked provider. Keep generated files out of the
publication copy.

Use `terraform fmt -check -recursive`, then in each root run
`terraform init -backend=false`, `terraform validate`, `terraform test`
and `tflint`. Tests mock AWS and use plan mode. Run Checkov with
`checkov -d . --framework terraform --skip-download` and scan source with
`gitleaks dir . --redact --max-target-megabytes 2`.

The remaining commands in this guide concern live, separately authorized
lab operations. They are not required for portfolio validation.

Only after confirming the prerequisites, check the returned identity privately
and compare to inventory before continuing. Stop on errors or mismatches.

```bash
: "${PRIVATE:?Set the private lab directory}"
test -f "$PRIVATE/lab.tfbackend"
aws sts get-caller-identity --profile test-admin --region us-east-1
```

Use this first-plan procedure once per root. Keep each initialized data
directory for subsequent operations. Never run a bare apply or change paths
to work around missing state. Preserve earlier plan files if regenerating.

```bash
(
  set -eu
  for root in forensics workload; do
    dir="$PRIVATE/$root"
    test -f "$dir/lab.tfvars"
    test ! -e "$dir/review.tfplan"
    export TF_DATA_DIR="$dir/data"
    terraform -chdir="$root" init -input=false -lockfile=readonly \
      -backend-config="$PRIVATE/lab.tfbackend"
    terraform -chdir="$root" plan -input=false \
      -var-file="$dir/lab.tfvars" -out="$dir/review.tfplan"
    terraform -chdir="$root" show -no-color "$dir/review.tfplan"
    sha256sum "$dir/review.tfplan"
  done
)
```

Review the complete plans privately. Expect 10 forensics and 9 workload
creates, zero changes or destroys. Reject unexpected targets. Confirm current
spending, remaining budget and approval of both exact plan hashes. After
approval only, recheck STS and each hash, then use the following one root at
a time, forensics first. Repeat with `root=workload` after verifying forensics.

```bash
root=forensics
export TF_DATA_DIR="$PRIVATE/$root/data"
terraform -chdir="$root" apply "$PRIVATE/$root/review.tfplan"
terraform -chdir="$root" output
```

Stop on partial failure. Preserve state and reconcile actual resources before
any retries. Retain both remote histories. If Terraform reports a failed
state upload, secure the emergency local file and stop for recovery review.

## Baseline acceptance and handoff

Use these outputs privately. Do not launch a simulation during deployment.

```bash
TF_DATA_DIR="$PRIVATE/workload/data" terraform -chdir=workload output lab
TF_DATA_DIR="$PRIVATE/forensics/data" terraform -chdir=forensics output investigation
```

Verify the dedicated VPC and /26 subnet, local-only routes, both empty groups
and exactly one baseline instance in that VPC. Inspect the instance and volume
by output IDs for standard credits, IMDSv2, no public address, no instance
profile and an encrypted 8 GiB gp3 disk. Verify role trust and inline policy.
Both groups intentionally have zero traffic rules. A later group swap alone
cannot demonstrate a connectivity change. The new VPC's default group is unused.

Verify S3 versioning, public blocks, ownership, TLS policy and SSE-S3, then
check the workgroup and Glue table location. Check only lab resources and
compare changes with the approved inventory. Stop at this baseline.

For the later manual exercise use a temporary assumed-role profile sourced
from `test-admin` with the output `simulation_role`. Verify its STS identity.
Use a single RunInstances request with the output AMI, subnet, workload group
and root device, t3.micro, standard credits, no public IP, required IMDSv2,
no key or instance profile and an encrypted 8 GiB gp3 root. Tag **both** instance
and volume with exactly `Lab=PB-02` and `Scenario=Simulation`. First verify
the request using EC2 dry run. The role permits regional console reads,
launch and launch-time tagging. EC2 inventory reads cover the Test region.
Future resource IDs require wildcards. IAM does not enforce a
one-instance count or 48-hour cutoff. The operator must enforce both.

## Evidence and cleanup boundaries

- Use the authorized Log Archive session separately for selected Test logs.
  Preserve compressed originals and record UTC acquisition time, source
  object and version, operator, size and SHA-256 in a private manifest.
  Obtain separate transfer authorization. Upload unique copies under
  `original/cloudtrail/`, manifests under `manifests/`, and verify downloaded
  hashes and version IDs. Store instance records in `configuration/` and
  retained analysis in `investigation/`. Only `results/` is disposable.
- Only the approved investigator role has ordinary object access under the
  bucket policy. Explicit denies protect original and manifest versions from
  deletion. Administrators can change policies. Versioning does not prevent
  replacement of the current version. Record version IDs. Preserve AMI and
  EBS snapshot identifiers independently before any approved eradication.
- Query `pb02_investigation.cloudtrail_events` in `pb02-investigation`.
  Filter by Test recipient, region and event time. The workgroup configures
  a 100 MiB per-query data scan cutoff. Athena cancels queries that exceed
  the configured limit. Canceled queries may still incur charges. Narrow
  the acquired dataset if necessary. Results expire after seven days,
  noncurrent results after one day. Originals have no automated expiration.
- The historical lab budget was $5–$10. Reassess current pricing and
  obtain separate spending approval for any reproduction. Limit each
  instance to 48 hours by operator tracking.
  The original planning estimate was about $1.09 for two such runs
  including root disks, plus queries,
  retained snapshots, S3 versions and applicable security service charges.
  Stopping leaves disk costs. Confirm remaining monthly budget before apply.
- Only after separate cleanup authorization and evidence verification,
  account for manual instances and ENIs first. Review a saved destroy plan
  for the workload root only using its original data directory and variables.
  Termination removes its root disk. Verify retained evidence, snapshots,
  AMIs and the forensics state remain available. Never empty the evidence
  bucket for convenience. Final retirement needs a separate retention review.

## Incident response execution and verification

The following procedure incorporates lessons identified during
the completed PB-02 Practice Lab 1 exercise. All actions remain
subject to the existing account, authorization, scope, cost,
evidence retention and cleanup safeguards.

### Evidence acquisition and integrity

1. Confirm the authorized investigation scope, AWS account,
   Region, operator identity and relevant UTC time range.
2. Acquire the relevant original compressed CloudTrail logs
   using the authorized Log Archive profile.
3. Validate file completeness against the source inventory and
   validate compression.
4. Generate and locally verify the SHA-256 checksum manifest.
5. After obtaining separate transfer authorization, upload the
   original logs to the designated evidence prefix.
6. Upload the corresponding checksum manifest to the
   designated manifest prefix during the same acquisition stage.
7. Download the retained evidence and manifest into a fresh
   private verification directory.
8. Compare the downloaded manifest against the trusted local
   manifest and verify every downloaded evidence file.
9. Confirm expected object counts and record object version
   identifiers where available. Verify intended versions.
10. Stop and investigate any missing objects, missing manifests
    or checksum mismatches before proceeding with analysis.

Preserve and verify separate manifests for pre-containment
configuration records and retained investigation artifacts using
the same upload and round-trip process. Preserve original evidence
and manifests unchanged. These checks demonstrate byte integrity
against the trusted manifest, not validation of the AWS-signed
CloudTrail digest chain or full evidence immutability.

### Investigation and timeline construction

- Analyze the acquired CloudTrail records using local jq
  processing and Athena SQL.
- Correlate successful and denied API requests with IAM
  session information and resource identifiers.
- Construct and review a preliminary UTC incident timeline
  before destructive eradication.
- Record event identifiers, actor attribution, resource
  identifiers, outcomes and supporting evidence.
- Reconcile the timeline with independent resource inventory
  and authorized changes. A successful API request does not
  establish organizational authorization.
- Update the timeline as containment, forensic acquisition,
  eradication and validation activities occur.
- Document uncertainty and any authorized emergency response
  actions that precede complete timeline reconstruction.

### Containment and forensic preservation

- Capture and preserve pre-containment EC2, EBS and network
  configuration evidence.
- Verify the intended target and dedicated containment
  security group before requesting approval. Account for all
  attached network interfaces and assess operational impact.
- Apply only the explicitly authorized containment change.
- Verify target security group associations and confirm that
  unaffected resources retain their approved configuration.
- Distinguish configuration changes from demonstrated
  network isolation. Identical security group rules do not
  establish a reduction in network connectivity. Existing
  tracked connections may persist after group changes.
- Acquire the separately approved forensic AMI and associated
  EBS snapshots before destructive eradication.
- Verify artifact availability, source provenance, encryption
  as required, and authorized sharing permissions.
- Document acquisition limitations, including any volatile
  evidence that was not collected. No-reboot AMI creation
  does not establish application or filesystem consistency.

### Eradication and workload cleanup

- Require explicit approval before terminating the suspect
  instance or deleting attached storage.
- Verify retained forensic artifacts and review the preliminary
  timeline before eradication. Verify artifact retention again
  after eradication.
- Generate and review a workload-only Terraform destroy plan.
- Confirm the intended account, workspace, backend, resource
  scope and approved saved plan before execution.
- Independently verify workload resource removal using AWS
  read-only inventory commands.
- Verify that the forensic AMI, EBS snapshots, S3 evidence,
  checksum manifests, Athena workgroup, Glue catalog and
  Terraform backend remain accessible.
- Reconcile the workload and forensics Terraform states.
- Confirm authorized AWS access remains functional.
- Review remaining storage costs and document retained
  resources requiring future retirement approval.

## Scanner review and deferred items

No findings are suppressed. Review before deployment and again if scope changes.

| Checkov IDs | Lab decision and residual risk |
|---|---|
| CKV_AWS_126, CKV2_AWS_41 | Basic monitoring and no instance role. No host management channel or one-minute instance metrics. |
| CKV2_AWS_5, CKV2_AWS_12 | Containment group stays unattached. Never use the new VPC default group, whose rules are unmanaged. |
| CKV2_AWS_11, CKV_AWS_18, CKV2_AWS_62 | No flow logs, server access logs or bucket notifications. Management events do not prove network or object-level visibility. |
| CKV_AWS_144, CKV_AWS_145 | Single region and SSE-S3 by design. No regional replica or customer key controls. |
| CKV_AWS_300 | Only incomplete results uploads are aborted automatically after one day. Review failed evidence uploads for ongoing storage charges. |

## Additional incident response practice objectives

The following objectives were identified for future practice
and were not implemented or validated during PB-02 Practice
Lab 1.

- Investigate EC2 launch template versions and determine
  whether unauthorized or insecure configuration could be
  propagated to replacement instances.
- Review launch template security settings, including
  approved AMI provenance, IMDSv2, security groups, IAM
  instance profiles and EBS encryption.
- Identify Auto Scaling group dependencies and configuration.
- Implement an approved remediated launch template version.
- Evaluate controlled instance replacement using an Auto
  Scaling instance refresh.
- Validate effective configuration on replacement instances,
  service health, rollback criteria and recurrence prevention.
- Preserve forensic evidence before replacing affected
  instances.

These objectives require separate architecture review,
threat modeling, cost assessment and implementation approval.
A forensic AMI must not be used as a trusted recovery image.
