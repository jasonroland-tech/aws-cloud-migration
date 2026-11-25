# Cutover runbook: legacy-portal-01

## Before the window (T minus 1 week)
- [ ] Replication healthy: MGN shows **Healthy**, lag under a few minutes
- [ ] Test launch passed `scripts/validate.sh` and the app owner signed off
- [ ] Launch settings final: instance type, subnet, security group `lakeview-migrated-portal`, instance profile `lakeview-migrated-server`
- [ ] Rollback plan reviewed (below); DNS TTL lowered to 60 seconds

## During the window
| Step | Time | Done |
| --- | --- | --- |
| 1. Announce start | 1:00 | |
| 2. **Freeze the source**: stop the app so no new data is written (`systemctl stop nginx cron`) | 1:05 | |
| 3. Wait for MGN lag to reach 0 (last snapshot after the freeze) | 1:10 | |
| 4. Launch **cutover** instance in MGN | 1:15 | |
| 5. Run `scripts/validate.sh` (records identical; heartbeat resumes with the AWS hostname) | 1:35 | |
| 6. **Go / no go** with the app owner | 1:45 | |
| 7. Point DNS / users at the AWS instance | 1:50 | |
| 8. Monitor for 30 minutes | 2:20 | |
| 9. **Finalize cutover** in MGN (stops replication) | 2:30 | |

## Rollback (any time before step 9)
1. Point DNS back at the source.
2. Restart the app on the source (`systemctl start nginx cron`).
3. Terminate the cutover instance; replication is still running, so you can try again next window.
**After step 9, rollback means a fresh migration**, so don't finalize until the owner signs off.

## After
- [ ] Source shut down (not deleted) for 2 weeks, then decommissioned
- [ ] Archive the source server in MGN; delete replication servers and staging disks
- [ ] Server added to Systems Manager patching (see aws-ssm-linux-ops)
