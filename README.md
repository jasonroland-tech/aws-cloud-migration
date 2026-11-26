# Server Migration to AWS with Application Migration Service

> **Loom walkthrough:** _link coming soon_

Wave 0 of Lakeview Health's data center exit: the legacy patient portal server, running in Azure as a stand in for on premises, rehosted to AWS with continuous block level replication (AWS MGN). The project covers the whole consulting workflow, not just the tool: discovery, a 6 Rs decision, a wave plan, test launch validation, a cutover runbook with freeze, go/no go and rollback, and decommissioning.

## What this proves

| Skill | Evidence |
| --- | --- |
| Migration planning | [Discovery and 6 Rs decision](docs/discovery.md), [wave plan](docs/wave-plan.md) |
| Rehost with MGN | Agent install, continuous replication, launch settings, test and cutover launches |
| Cross cloud | Source in Azure ([`create-source-vm.sh`](scripts/create-source-vm.sh)), target in AWS |
| Secure migration | Agent installed with temporary SSO credentials, no IAM access keys; no SSH rule on the source |
| Validation | [`validate.sh`](scripts/validate.sh) compares records and confirms the app runs on AWS |
| Cutover discipline | [Runbook](docs/cutover-runbook.md): freeze, lag to zero, validate, go/no go, finalize, rollback window |
| Day 2 operations | Migrated server lands with an SSM instance profile and the SSM agent, no SSH |

## Results

| Test | Expected | Result |
| --- | --- | --- |
| Initial sync | Source server healthy in MGN | _pending_ (time: __ min) |
| Test launch | `validate.sh` all PASS, AWS hostname in heartbeat | _pending_ |
| Cutover | Validated after freeze; downtime __ min | _pending_ |
| Managed after cutover | Instance online in Systems Manager | _pending_ |
| Cleanup | Replication resources, instances and Azure group deleted | _pending_ |

## Engineering standards

- **Every push:** format and validate checks, tests, and a Trivy scan for misconfigurations and committed secrets, published to the repo's Security tab.
- **Dependabot** opens weekly pull requests to keep GitHub Actions, Terraform providers, packages and base images current.
- **Changes go through pull requests** with a template (what and why, testing, risk and rollback, security impact) and a CODEOWNERS review.

## Run it

See [LAB-GUIDE.md](LAB-GUIDE.md).
