# Lab guide: migrate a server to AWS (rehost with MGN)

**Scenario:** Lakeview's data center contract ends this year. Wave 0 is the legacy patient portal server. You run it end to end the way a migration consultant does: discovery, a 6 Rs decision, continuous block level replication with AWS Application Migration Service (MGN), a test launch that's validated and signed off, then a cutover with a freeze, a go/no go, and a rollback plan.

The "data center" is an **Azure VM**, so you also get to say you've moved a workload between clouds.

**Four parts, 40 to 45 minutes each** (replication runs in the background; you write the runbook while it syncs).
**Cost:**
- MGN is free for 90 days per server.
- The replication server, staging disk and test instances cost about $1 to $3 if you finish within a couple of days.
- The Azure B1s VM is about $0.01 an hour.
- Part 4's load balancer and two t3.micro copies are about $0.04 an hour together.
- **Clean up at the end of Part 4.**

📸 = screenshot for the README. Redact account IDs, subscription IDs and IPs.

## Before you start

- [ ] [aws-landing-zone](https://github.com/jasonroland-tech/aws-landing-zone) done; `aws sso login --profile lakeview-dev && export AWS_PROFILE=lakeview-dev`
- [ ] **Azure subscription** (the Lakeview one from your hybrid identity labs) and the Azure CLI: `brew install azure-cli`, then `az login`
- [ ] State bucket from [aws-app-platform](https://github.com/jasonroland-tech/aws-app-platform) Part 1

## Part 1: Discovery and landing spot (40 min)

**1. Create the legacy server.**
```bash
scripts/create-source-vm.sh
```
Open the printed URL after 2 to 3 minutes. Click **heartbeat**: a new line every minute. That's data that keeps changing during replication, like a real server. 📸

**2. Discovery.** Fill in [`docs/discovery.md`](docs/discovery.md). Check facts on the server without SSH:
```bash
az vm run-command invoke -g rg-lakeview-legacy -n legacy-portal-01 --command-id RunShellScript \
  --scripts "cat /etc/os-release | head -2; df -h /; ss -tlnp; ls /etc/cron.d" --query 'value[0].message' -o tsv
```
Read the 6 Rs table and the decision: **rehost** now, modernize later.
*Why:* in interviews, "how did you decide what to migrate and how" matters as much as the clicks.

**3. Build the landing spot.**
```bash
cd infra
echo "my_ip = \"$(curl -s https://checkip.amazonaws.com)\"" > terraform.tfvars
terraform init -backend-config="bucket=lakeview-tfstate-$(aws sts get-caller-identity --query Account --output text)"
terraform apply
```
This creates a security group (HTTP from you only) and an instance profile so the migrated server is managed by Systems Manager.

**4. Initialize MGN.** AWS console (dev account, **us-east-2**) > Application Migration Service > **Get started** > keep the default replication template > **Set up service**. 📸 the replication template: staging subnet, t3.small replication server, EBS encryption.

## Part 2: Replicate (45 min, mostly waiting)

**5. Install the agent without access keys.**
```bash
cd .. && scripts/install-mgn-agent.sh
```
The script borrows **short lived** credentials from your SSO session (`aws configure export-credentials`). Most guides tell you to create an IAM user with access keys; this way nothing long lived is ever created. The agent then uses credentials MGN issues to it.

**6. Watch replication.** MGN > Source servers > `legacy-portal-01`: **Initial sync** with a progress bar. It takes 20 to 40 minutes for the 30 GB disk. 📸
*What's happening:* the agent copies the disk block by block to a staging disk in AWS, then streams every change, so AWS always holds a nearly current copy.

**7. While it syncs: launch settings.** Source server > **Launch settings**:
- General: instance type right sizing **off**, instance type **t3.small**.
- EC2 launch template > Modify > security group **`lakeview-migrated-portal`**, IAM instance profile **`lakeview-migrated-server`**, subnet: a default subnet with auto assigned public IP. Set it as the **default version**.
- Post launch actions: turn on **install the Systems Manager agent**.

**8. While it syncs: read the runbook.** [`docs/cutover-runbook.md`](docs/cutover-runbook.md). Note the freeze step and that **rollback is only possible before finalize**.

When the status says **Ready for testing**, continue.

## Part 3: Test and cut over (40 min)

**9. Test launch.** Source server > Test and cutover > **Launch test instance**. When EC2 shows it running:
```bash
scripts/validate.sh <azure-ip> <test-instance-public-ip>
```
All PASS. The target's heartbeat lines show an **AWS hostname** (`ip-172-31-…`): the same server, now running in AWS. 📸 the output. Then Test and cutover > **Mark as ready for cutover** (this terminates the test instance).

**10. Cut over, following the runbook.**
1. **Freeze** the source:
   ```bash
   az vm run-command invoke -g rg-lakeview-legacy -n legacy-portal-01 --command-id RunShellScript --scripts "systemctl stop cron"
   ```
2. Wait until MGN shows lag near 0.
3. **Launch cutover instance**, then run `scripts/validate.sh` again. 📸
4. Go / no go: you're the app owner, so decide.
5. **Finalize cutover.** Replication stops; the AWS instance is now production.
6. Confirm it's managed like the rest of the fleet: Systems Manager > Fleet Manager shows the migrated server. 📸

**11. Write the result.** In the README, record initial sync time, test launch result, cutover duration (freeze to validated) and downtime.

## Part 4: Make it highly available (45 min)

A single migrated server is still one server: if it fails, the portal is down. Now you run copies of it in different availability zones behind a load balancer, the way a client's "make it reliable" request is usually solved.

**12. Make a golden image of the migrated server.**
```bash
aws ec2 create-image --instance-id <cutover-instance-id> --name lakeview-portal-golden-$(date +%Y%m%d) --description "Migrated portal after cutover"
```
It prints an `ImageId`. Wait until EC2 > AMIs shows it **Available** (a few minutes). *Why:* an AMI is a snapshot of the whole server. Every copy starts from exactly the migrated, validated server.

**13. Build the load balancer and Auto Scaling group.** Add `golden_ami_id = "ami-..."` to `infra/terraform.tfvars`, then:
```bash
cd infra && terraform plan && terraform apply
terraform output portal_url
```
[`scale.tf`](infra/scale.tf) creates: an Application Load Balancer that only you can reach, copies that accept traffic **only from the load balancer**, an Auto Scaling group of **2 to 4** copies spread across availability zones, health checks through the load balancer, and a rule that adds copies when average CPU stays above 50%. 📸 EC2 > Target groups > `lakeview-portal` showing 2 **healthy** targets in different zones.

**14. Prove the traffic is spread.** Each copy writes its own hostname into the heartbeat once a minute:
```bash
for i in $(seq 1 6); do curl -s <portal_url>/heartbeat.txt | tail -1; done
```
Two different `ip-172-31-...` hostnames take turns. 📸

**15. Break a copy on purpose.** EC2 > Instances > one `lakeview-portal` instance > **Terminate**. Keep refreshing the portal URL: it **keeps working** on the other copy. Within a few minutes Auto Scaling launches a replacement. 📸 Auto Scaling groups > `lakeview-portal` > **Activity** showing the replacement.

**16. Point DNS at the load balancer (optional, needs a domain).** If you own a Route 53 domain, set `dns = { zone_id = "Z...", name = "portal.yourdomain.com" }` and apply. The record points at the **load balancer**, never at one server, so copies can come and go behind one name. Without a domain, the `portal_url` above is that name.

**What this doesn't fix, and why that matters:** each copy has its **own** `records.csv` on its own disk. Reads work, but a change saved on one copy wouldn't appear on the other. Scaling a stateful server means moving its data somewhere shared, such as Amazon RDS. That's the next step in the 6 Rs: **replatform**. Say this in interviews; it's the difference between copying servers and designing for scale.

**17. Clean up everything.**
- `cd infra && terraform destroy` (load balancer, Auto Scaling group and copies go first).
- EC2 > AMIs > `lakeview-portal-golden-...` > **Deregister**, then EC2 > Snapshots > delete its snapshot.
- MGN > source server > Actions > **Mark as archived** (deletes replication resources). Check that the replication server instance and staging volumes are gone from EC2.
- EC2: terminate the cutover instance.
- Azure: `az group delete -n rg-lakeview-legacy --yes`

## Interview talking points

- **"Walk me through a migration."** Discovery, 6 Rs, wave plan, continuous replication, test launch with validation and sign off, freeze, cutover, go/no go, finalize, decommission.
- **"How do you limit downtime?"** Replication keeps the copy current, so downtime is only the freeze to validated window, minutes, not hours.
- **"What's your rollback?"** Until finalize, point traffic back at the source and restart it; replication is still running.
- **"The client says the site can't go down. What do you build?"** Copies in at least two availability zones behind a load balancer, Auto Scaling to replace failed copies, and DNS pointed at the load balancer. Then move shared data off the servers so copies can scale safely.
- **"Security during migration?"** No access keys (temporary SSO credentials for the agent), encrypted staging and target disks, HTTP only from the tester, and SSM instead of SSH after cutover.
