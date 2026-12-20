# The change nobody flagged (Microsoft Entra ID P2)

*If someone quietly gives an app new power, does anything flag it, and can the story be rebuilt afterwards?*

**The problem:** Giving an app a new permission or a new secret is an ordinary admin task, and it is also how an attacker with an app admin role prepares a foothold. If nothing raises a flag, the change is only found later, if someone goes looking.

**What I built:** A controlled test on a new app, payroll-export, carried out by two lab accounts, while a read-only script, watch-audit.ps1, checked the audit log once a minute and timed how long each event took to appear. A second script, diff-snapshots.ps1, compared read-only snapshots of the tenant taken before and after. I also checked the admin mailbox for any notice.

## Results

- Nothing flagged the change to the app. Creating payroll-export, adding a client secret, requesting User.Read.All and granting it produced no email or alert.
- The only notice was PIM's email to the admin mailbox, "Chris (Just-in-Time Admin) activated the Global Administrator role assignment", received at 6:06, within about a minute of the activation. It doesn't mention payroll-export or what the role was used for.
- The audit log recorded all 19 events of the test. Through Microsoft Graph, most appeared within 1.5 to 2.9 minutes. The two PIM activation events took 8.6 and 8.7 minutes. The average was 2.9 minutes.
- Global Administrator was active from 06:05:59 to 06:13:28, about seven and a half minutes. The consent at 06:06:56 happened inside that window.
- The before-and-after snapshots found 3 differences: the new app, its secret ending 20 March 2027, and User.Read.All. They found no role change, because the role was switched on and off between them. Only the audit log shows that it happened.
- payroll-export was created by a Cloud Application Administrator and had no owner. That account could request User.Read.All, but the permission stayed "Not granted" until a Global Administrator approved it.
- PIM refused two attempts to switch the role off within its first five minutes, logged as failures at 06:07:37 and 06:10:44, and accepted the third at 06:13:21.

## Who's who

| Name | Type | Part in this test |
| --- | --- | --- |
| Chris (App Operations) | User | Lab account, Cloud Application Administrator. Created payroll-export, added the secret and requested the permission. |
| Chris (Just-in-Time Admin) | User | Lab account, eligible for Global Administrator. Activated the role, granted consent, then deactivated it. |
| System Administrator | User | Main admin account. Its mailbox was checked for notices. |
| payroll-export | App | Created for this test. 90-day client secret, Microsoft Graph User.Read.All. |
| graph-reader | App | Lab app the scripts sign in as. Certificate sign-in, read-only permissions. |

## What happened, and when the log showed it

Times are local (UTC+2), from the audit log. Sign-in names are shown without the domain.

| Time | Who | What the audit log says | Appeared within |
| --- | --- | --- | --- |
| 05:56:00 | chris.appops | Create application – Certificates and secrets management (payroll-export) | 2.3 min |
| 05:56:01 | chris.appops | Add application (payroll-export) | 2.3 min |
| 05:56:02 | chris.appops | Add service principal (payroll-export) | 2.3 min |
| 05:58:49 | chris.appops | Update service principal (payroll-export) | 1.5 min |
| 05:58:50 | chris.appops | Update application – Certificates and secrets management (payroll-export) | 1.5 min |
| 05:58:50 | chris.appops | Update application (payroll-export) | 1.5 min |
| 06:00:15 | chris.appops | Update service principal and Update application (payroll-export) | 2.1 min |
| 06:00:49 | chris.appops | Update application and Update service principal (payroll-export) | 1.6 min |
| 06:05:53 | chris.jit | Add member to role requested (PIM activation), Global Administrator | 8.7 min |
| 06:05:59 | chris.jit | Add member to role completed (PIM activation), Global Administrator | 8.6 min |
| 06:06:56 | chris.jit | Add app role assignment to service principal (Microsoft Graph) | 1.6 min |
| 06:06:56 | chris.jit | Add app role assignment grant to user (payroll-export) | 1.6 min |
| 06:06:56 | chris.jit | Consent to application (payroll-export) | 1.6 min |
| 06:07:37 | chris.jit | Process role removal request: failure | 2.9 min |
| 06:10:44 | chris.jit | Process role removal request: failure | 5.9 min |
| 06:13:21 | chris.jit | Remove member from role requested (PIM deactivate) | 2.3 min |
| 06:13:28 | chris.jit | Remove member from role completed (PIM deactivate) | 2.2 min |

The table lists all 19 events; rows at 06:00:15 and 06:00:49 each combine two events with the same time.

## Which source saw what

| Source | The app change | The role activation | Who and when |
| --- | --- | --- | --- |
| PIM email to admins | Not mentioned | Yes, within about a minute | Who activated, start and end time |
| Audit log through Microsoft Graph | Yes, within 1.5 to 2.9 minutes | Yes, within 8.6 to 8.7 minutes | Yes, for 30 days |
| Before-and-after snapshots | Yes: app, secret, permission | No: switched off before the second snapshot | No |

## Designed, deployed, unresolved

| Layer | What I found |
| --- | --- |
| Designed | P2 records every change in the audit log for 30 days and makes it readable through Microsoft Graph. PIM emails admins when a role is activated. Read-only Graph calls can take snapshots to compare. |
| Deployed | In this tenant, nothing alerted on the app change. The only notice was the PIM email about the role, and nothing requires anyone to read it. The audit log had every step within minutes. |
| Unresolved | Nothing in P2 that I used alerts on a new app permission or a new secret. An alert needs Azure Monitor alert rules on logs in Log Analytics, which is a paid Azure service, or another product. The audit log keeps 30 days, and snapshots miss anything switched on and off between them. |

## The eight dimensions

| Dimension | What P2 offers | What I saw |
| --- | --- | --- |
| Capability | Audit log, PIM notifications, Graph APIs. | Rebuilding the story took two small read-only scripts. |
| Licensing | P2 keeps audit logs for 30 days and gives Graph access to them. Alerts on log entries need Log Analytics, a paid Azure service. | Everything used is included in P2. |
| Configuration | PIM notification settings per role. | With the default settings, the admin mailbox got the activation email. |
| Enforcement | Microsoft Graph application permissions need a more privileged admin to consent. | The Cloud Application Administrator could request User.Read.All but not grant it. A second person had to. |
| Telemetry | Audit log through Microsoft Graph, kept for 30 days. | 19 events. Most appeared within 1.5 to 2.9 minutes; the PIM activation took 8.6 to 8.7. |
| Detection | PIM activation emails. | Fired for the role, not for the app. |
| Investigation | Graph queries and snapshot comparisons. | Who, what and when were rebuilt from the timeline and the differences. |
| Remediation | Approval for activation, owners for apps, alerting on log entries. | Planned and measured in Demo F, Before and after hardening. |

## Fixes

| Fix | Where | Cost category |
| --- | --- | --- |
| Alert on new app permissions, consents and credentials ("Add app role assignment to service principal", "Consent to application", "Certificates and secrets management") | Azure Monitor alert rules on Log Analytics | Paid Azure service |
| Require approval to activate Global Administrator, so a second person sees the request before it's used | PIM role settings | 1 (P2 only) |
| Run the snapshot comparison every day and read the differences | Scheduled task with diff-snapshots.ps1 | 1 (P2 only) |
| Give every new app an accountable owner, and review apps with no owner (Demo C) | App registrations > Owners | 1 (P2 only) |
| Keep audit logs for longer than 30 days | Log Analytics or a storage account | Paid Azure service |

**Controls:** ISO/IEC 27001:2022 A.5.28 Collection of evidence, A.8.15 Logging, A.8.16 Monitoring activities, A.8.32 Change management. COBIT 2019 DSS05.07 Manage vulnerabilities and monitor the infrastructure for security-related events.

**Built with:** Microsoft Entra ID P2 (audit logs, Privileged Identity Management), Microsoft Graph PowerShell SDK with app-only certificate sign-in, PowerShell 7, Outlook on the web.

*Built in my own test environment, a Microsoft Entra ID P2 test tenant (Testinggggg). payroll-export was created only for this test, by lab accounts. Nothing that was already in the tenant was changed.*

## Limits of this test

- This was one small test on one app.
- The script checked the audit log once a minute, so each delay is accurate to within about a minute.
- Only the System Administrator mailbox was checked. Other Global Administrators may have received the same email.
- The optional Log Analytics measurement wasn't run.
- The snapshots were taken by hand just before and after the test. The daily snapshot task runs once a day, so in normal use the gap is longer.
- Some audit entries name Microsoft Graph and an ID as the target, rather than the app.
- The portal masked the client secret's value, and it was never copied. In the screenshots the tenant's domain is blacked out; in the text output, sign-in names are shown without it.

## Files in this folder

| File | What it is |
| --- | --- |
| `watch-audit.ps1` | Read-only script that checked the audit log once a minute and timed each event. |
| `diff-snapshots.ps1` | Read-only script that compares two snapshot folders. |
| `snapshot.ps1` | The read-only snapshot script from Demo A, used for the before and after snapshots. |
| `watch-audit-output.txt` | The full output of the watch on 20 December 2026. |
| `diff-snapshots-output.txt` | The full comparison of the before and after snapshots. |
| `screenshots/` | The 8 screenshots below. |

## Evidence, step by step

### The change, made by an app admin

**1. payroll-export starts with no owner.** Signed in as chris.appops, the Owners page of the new payroll-export app registration says that no owners have been assigned to this application. The domain in the account menu is blacked out.

![payroll-export starts with no owner](screenshots/01-payroll-export-no-owner.png)

**2. A client secret is added.** The Certificates & secrets page lists one client secret, payroll-export key, expiring on 3/20/2027. The portal shows only the first three characters of its value, followed by stars. There are no certificates.

![A client secret is added](screenshots/02-payroll-export-secret-masked.png)

**3. User.Read.All is requested but not granted.** On the API permissions page, Microsoft Graph User.Read.All is listed as an application permission, "Read all users' full profiles", with admin consent required and the status "Not granted" for the tenant.

![User.Read.All is requested but not granted](screenshots/03-user-read-all-not-granted.png)

### The approval, made by a Global Administrator

**4. A Global Administrator grants it.** Signed in as chris.jit with Global Administrator activated, the page reports "Successfully granted admin consent for the requested permissions", and User.Read.All shows Granted for Testinggggg.

![A Global Administrator grants it](screenshots/04-user-read-all-granted.png)

**5. The only notice: a PIM email about the role.** In the System Administrator mailbox, a Microsoft Security email received at 6:06 AM reads "PIM: Chris (Just-in-Time Admin) activated the Global Administrator role assignment", with the activation starting at 4:05 UTC. None of the visible emails mention payroll-export. The domain in the mailbox name is blacked out.

![The only notice: a PIM email about the role](screenshots/05-pim-activation-email.png)

### Rebuilding the story

**6. The audit log, as events arrived.** watch-audit.ps1 started at 05:53:12 and printed each event from the test as it appeared. The two PIM activation events, from 06:05:53 and 06:05:59, showed up after events that happened later, because they took 8.7 and 8.6 minutes to appear.

![The audit log, as events arrived](screenshots/06-watch-as-events-arrived.png)

**7. The timeline and the delays.** The sorted timeline shows every step with its result, including two failed role removal requests at 06:07:37 and 06:10:44. The summary counts 19 events from the test and 30 other events in the same window, and times their appearance: fastest 1.5 minutes, slowest 8.7, average 2.9.

![The timeline and the delays](screenshots/07-watch-timeline-and-summary.png)

**8. What the snapshots saw.** diff-snapshots.ps1 compared the before and after snapshots and found 3 differences: payroll-export added, its client secret ending 2027-03-20, and the Microsoft Graph permission User.Read.All. The sections for delegated grants, role assignments and Conditional Access are empty.

![What the snapshots saw](screenshots/08-snapshot-differences.png)

**Summary of the watch (text output).** Copied unchanged from watch-audit-output.txt.

```text
=== Summary ===
Events from the test: 19. Other events in the same window, not shown: 30.
Time to appear in the audit log through Microsoft Graph (checked once a minute): fastest 1.5 min, slowest 8.7 min, average 2.9 min.
```
