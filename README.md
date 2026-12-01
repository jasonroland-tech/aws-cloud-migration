# Server Migration to AWS with Application Migration Service

> **Loom walkthrough:** _link coming soon_

**AWS Lab 8 of the Lakeview Health cloud engineering series.**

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
| High availability | Golden AMI of the migrated server, 2 to 4 copies across availability zones behind an ALB, Auto Scaling on CPU, self healing tested ([`scale.tf`](infra/scale.tf)) |
| DNS | Optional Route 53 alias to the load balancer, never to a single server |

## Results

| Test | Expected | Result |
| --- | --- | --- |
| Initial sync | Source server healthy in MGN | _pending_ (time: __ min) |
| Test launch | `validate.sh` all PASS, AWS hostname in heartbeat | _pending_ |
| Cutover | Validated after freeze; downtime __ min | _pending_ |
| Managed after cutover | Instance online in Systems Manager | _pending_ |
| High availability | 2 healthy targets in different zones; heartbeat shows both hostnames | _pending_ |
| Self healing | Terminated copy replaced by Auto Scaling, portal stayed up | _pending_ |
| Cleanup | Load balancer, copies, AMI, replication resources and Azure group deleted | _pending_ |

## Engineering standards

- **Every push:** format and validate checks, tests, and a Trivy scan for misconfigurations and committed secrets, published to the repo's Security tab.
- **Dependabot** (paused until this project is built) will open grouped monthly pull requests to keep GitHub Actions, Terraform providers, packages and base images current.
- **Changes go through pull requests** with a template (what and why, testing, risk and rollback, security impact) and a CODEOWNERS review.

## Run it

See [LAB-GUIDE.md](LAB-GUIDE.md).

---

## Lakeview Health cloud engineering series

| # | Project | Focus |
| --- | --- | --- |
| 1 | [aws-landing-zone](https://github.com/jasonroland-tech/aws-landing-zone) | Organizations, SCPs, org CloudTrail, Okta sign in |
| 2 | [aws-app-platform](https://github.com/jasonroland-tech/aws-app-platform) | VPC, ECS Fargate, ALB with WAF, Multi AZ RDS |
| 3 | [aws-cicd-oidc](https://github.com/jasonroland-tech/aws-cicd-oidc) | GitHub Actions to ECS with OIDC, no stored keys, then Terraform through a PR pipeline |
| 4 | [docker-kubernetes-lab](https://github.com/jasonroland-tech/docker-kubernetes-lab) | Docker, Kubernetes, Helm, then EKS |
| 5 | [aws-ssm-linux-ops](https://github.com/jasonroland-tech/aws-ssm-linux-ops) | Linux and Windows fleet ops with Systems Manager |
| 6 | [aws-observability-dr](https://github.com/jasonroland-tech/aws-observability-dr) | Alarms, backups, restore testing and a cost review |
| 7 | [aws-security-automation](https://github.com/jasonroland-tech/aws-security-automation) | GuardDuty, Security Hub, auto remediation, DynamoDB audit log |
| 8 | **aws-cloud-migration** (this repo) | Rehost an Azure VM with MGN, then make it highly available |

Identity and access management labs: see the [identity lab series](https://github.com/jasonroland-tech/active-directory-lab#lakeview-health-identity-lab-series).
