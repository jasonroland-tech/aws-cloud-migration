# Discovery: legacy-portal-01

Fill this in during Part 1. In a real migration, every server gets one before it's assigned to a wave.

| Question | Answer |
| --- | --- |
| Application | Lakeview legacy patient portal |
| Business owner / technical owner | Clinical Applications / Infrastructure |
| OS and version | Ubuntu 22.04 (check: `cat /etc/os-release`) |
| CPU / RAM / disk | 1 vCPU / 1 GB / 30 GB (Azure Standard_B1s) |
| What runs on it | nginx (port 80), cron job writing a heartbeat every minute |
| Where data lives | `/opt/lakeview/data/` on the OS disk |
| Inbound dependencies | Users over HTTP (port 80) |
| Outbound dependencies | None besides package repos |
| Peak hours / allowed downtime | Clinic hours 7 AM to 7 PM; cutover window Sunday 1 to 3 AM |
| RTO / RPO for this app | 4 hours / 1 hour |
| Compliance | Treated as PHI: encrypted at rest on AWS, access logged |

## Migration strategy (the 6 Rs)

| Option | Fit? | Why |
| --- | --- | --- |
| Retire | No | Still used by clinics |
| Retain | No | The data center contract is ending |
| **Rehost (lift and shift)** | **Yes** | Fastest, lowest risk, no code changes. Modernize after it's in AWS |
| Replatform | Later | Could move to ECS like the new portal once stable |
| Refactor | Later | Part of the long term portal rewrite |
| Repurchase | No | No SaaS equivalent |

**Decision:** rehost with AWS Application Migration Service, then replatform in a later wave.
