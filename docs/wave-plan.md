# Wave plan (example)

Servers move in waves, simplest and least critical first, so the team learns on low risk systems.

| Wave | Servers | Why this order | Window |
| --- | --- | --- | --- |
| 0 (pilot) | legacy-portal-01 | One server, no database, owner engaged. Proves the process | Week 1 |
| 1 | File server, intranet wiki | Low risk, few dependencies | Week 3 |
| 2 | Reporting servers (3) | Depend on the database; moved together | Week 5 |
| 3 | Patient records database | Highest risk; moved last with a full rehearsal | Week 8 |
