# Ranking the risky apps (Microsoft Entra ID P2)

*Which apps in the tenant are the most dangerous, and why?*

**The problem:** Apps get their permissions once and usually keep them. The portal shows an app's permissions one app at a time, so nobody sees which apps combine wide permissions, weak credentials, missing owners and no recent use.

**What I built:** A read-only PowerShell script, risky-apps.ps1, that signs in as graph-reader with a certificate and scores every app in the tenant against 8 written rules: what the app can do, how easy it is to take over (owners and credentials), and whether anyone uses it. Every point comes with its reason, so the score can be checked by hand. I planted three apps with realistic weak spots, hr-sync, mail-archive and team-calendar, next to fin-sync from Demo A.

## Results

- 56 apps were scored. 50 got at least one point. The top score, 8, is shared by fin-sync, hr-sync and two managed-environment apps that hold Global Administrator.
- All 4 apps that hold Global Administrator are registered outside this tenant, so their owners and credentials can't be seen from here. Two of them also hold delegated write permissions for every user, such as DeviceManagementApps.ReadWrite.All.
- 37 of the 49 app registrations have no owner, so nobody is accountable for them. One of them is mail-archive, which can read every mailbox.
- 6 apps have an active client secret. hr-sync's lasts 730 days, the longest the Azure portal offers.
- One app from other work is owned by a guest account and two members with no admin role, and has a client secret.
- team-calendar can change calendars and send mail as every user, but scored only 3: its owner holds an admin role, so the owner rule added nothing.
- Microsoft's app sign-in report showed no sign-in for graph-reader, even though it had just signed in to run the script. Checking the sign-in logs for the 15 apps with no recent report entry found that sign-in, and graph-reader's score fell from 2 to 1.
- User consent is set to "Let Microsoft manage your consent settings", with popular mail clients allowed, and users can ask an admin to approve other apps.

## Who's who

| Name | Type | Part in this test |
| --- | --- | --- |
| hr-sync | App | Planted for this test. User.ReadWrite.All, a 730-day client secret, owned by Operations Coordinator. |
| mail-archive | App | Planted for this test. Mail.Read, a 365-day client secret, no owner. |
| team-calendar | App | Planted for this test. Delegated Calendars.ReadWrite and Mail.Send for every user, owned by Chris (App Operations). |
| fin-sync | App | Lab app from Demo A. AppRoleAssignment.ReadWrite.All, owned by Finance Analyst. |
| graph-reader | App | Lab app the script signs in as. Certificate sign-in, five read-only permissions. |
| Operations Coordinator | User | Lab account with no admin role. Owner of hr-sync. |
| Finance Analyst | User | Lab account with no admin role. Owner of fin-sync. |
| Chris (App Operations) | User | Lab account. Cloud Application Administrator. Owner of team-calendar. |
| ProvisioningHealthPME, managedenvironments-ar-tenant-connector-ame, MCAPSGov-AutomationApp, MCAPSGovernance-AutomationApp | App | Owned by the managed environment. Hold Global Administrator. Scored but not changed. |
| SharePoint Online Web Client Extensibility | App | One of Microsoft's own apps. |
| Other app 1 to Other app 46 | App | Apps already in the tenant from other work. Names withheld; scored and counted. |

## The scoring rules

Each rule adds points once. An app gets either the 5-point or the 3-point permission rule, not both.

| Points | Rule |
| --- | --- |
| +5 | Holds Global Administrator, or a Microsoft Graph permission that lets it grant itself Global Administrator (RoleManagement.ReadWrite.Directory, AppRoleAssignment.ReadWrite.All) |
| +3 | Otherwise, holds another high-impact Microsoft Graph application permission (any *.ReadWrite.All, Mail.Read, Mail.ReadWrite, Mail.Send, Files.Read.All, Sites.Read.All, Sites.FullControl.All) |
| +2 | Has delegated permissions granted for every user that can write, send mail, or read mail or files |
| +2 | Is owned by a user who holds no admin role, or by a guest |
| +1 | Has a client secret (a password) rather than only certificates |
| +1 | Has a credential that lasts more than one year (366 days) |
| +1 | Is registered in this tenant and has no owner |
| +1 | Holds a permission but has no sign-in in the last 30 days |

## The ranking

The top 17 apps from the second run. The full list, with every reason, is in risky-apps-output.txt.

| Rank | App | Score | Points |
| --- | --- | --- | --- |
| 1 | fin-sync | 8 | +5 AppRoleAssignment.ReadWrite.All; +2 owner with no admin role; +1 no sign-in |
| 2 | hr-sync | 8 | +3 User.ReadWrite.All; +2 owner with no admin role; +1 client secret; +1 secret lasts 730 days; +1 no sign-in |
| 3 | managedenvironments-ar-tenant-connector-ame | 8 | +5 holds Global Administrator; +2 delegated write permissions for every user; +1 last sign-in 25 May 2026 |
| 4 | ProvisioningHealthPME | 8 | +5 holds Global Administrator; +2 delegated write permissions for every user; +1 last sign-in 25 Oct 2026 |
| 5 | mail-archive | 6 | +3 Mail.Read; +1 no owner; +1 client secret; +1 no sign-in |
| 6 | MCAPSGov-AutomationApp | 6 | +5 holds Global Administrator; +1 last sign-in 26 Aug 2026 |
| 7 | Other app 1 | 6 | +3 IdentityRiskEvent.ReadWrite.All; +1 no owner; +1 client secret; +1 no sign-in |
| 8 | Other app 2 | 6 | +3 User.ReadWrite.All and 6 more; +2 delegated write permissions for every user; +1 no sign-in |
| 9 | MCAPSGovernance-AutomationApp | 5 | +5 holds Global Administrator |
| 10 | Other app 3 | 4 | +2 owned by a guest account and two members with no admin role; +1 client secret; +1 last sign-in 29 Sep 2026 |
| 11 | SharePoint Online Web Client Extensibility | 3 | +2 delegated Files.ReadWrite.All and more for every user; +1 no sign-in |
| 12 | team-calendar | 3 | +2 delegated Calendars.ReadWrite and Mail.Send for every user; +1 no sign-in |
| 13 | Other app 4 | 3 | +2 delegated write permissions for every user; +1 last sign-in 17 Nov 2026 |
| 14 | Other app 5 | 3 | +1 no owner; +1 client secret; +1 last sign-in 25 Oct 2026 |
| 15 | Other app 6 | 2 | +1 no owner; +1 client secret |
| 16 | Other app 7 | 2 | +2 delegated write permissions for every user |
| 17 | graph-reader | 1 | +1 no owner |

Ranks 18 to 50 are 33 more apps with 1 point each: 32 for having no owner, and 1 for holding a permission with no sign-in in 30 days.

## Designed, deployed, unresolved

| Layer | What I found |
| --- | --- |
| Designed | P2 lets an admin see each app's permissions, require admin consent for powerful ones, choose who can consent, and read every grant, owner, credential and sign-in through Microsoft Graph. |
| Deployed | In this tenant, 50 of 56 apps scored at least one point. 37 of 49 app registrations have no owner, and all four apps that hold Global Administrator are registered outside the tenant. User consent is managed by Microsoft, and admin consent requests are on. |
| Unresolved | Nothing in P2 that I used ranks every app by risk: the portal shows one app at a time. Microsoft's ranked view, app governance, comes with Defender for Cloud Apps, which is part of Microsoft 365 E5 but not Entra ID P2. The "Remove unused applications" recommendation needs Workload ID Premium. And the app sign-in report lagged behind the sign-in logs. |

## The eight dimensions

| Dimension | What P2 offers | What I saw |
| --- | --- | --- |
| Capability | Per-app permission pages, consent settings, and Graph APIs for grants, owners, credentials and sign-ins. | Ranking 56 apps took a custom script. |
| Licensing | The script reads directory data, consent settings and sign-in data; sign-in data in Graph needs P1 or P2. App governance needs Defender for Cloud Apps; the "Remove unused applications" recommendation needs Workload ID Premium. | The tenant has Microsoft 365 E5, which includes Defender for Cloud Apps. App governance wasn't used, to keep this a P2-only test. |
| Configuration | User consent settings and admin consent requests. | Let Microsoft manage your consent settings, popular mail clients allowed, admin consent requests on. |
| Enforcement | Application permissions need an admin to consent. | Every planted permission needed admin consent, and an admin gave it. Consent rules don't stop an admin from granting too much. |
| Telemetry | App sign-in activity report and sign-in logs, kept for 30 days on P2. | The report showed no sign-in for graph-reader, which had just signed in. The logs corrected it. |
| Detection | Not tested here. | Demo B looks at detection. |
| Investigation | Graph queries over permissions, owners, credentials and sign-ins. | One read-only run scored 56 apps and gave the reason for every point. |
| Remediation | Remove unneeded permissions, use certificates, add owners, revoke unused grants. | Planned and measured in Demo F, Before and after hardening. |

## Fixes

| Fix | Where | Cost category |
| --- | --- | --- |
| Remove AppRoleAssignment.ReadWrite.All from fin-sync and User.ReadWrite.All from hr-sync, or narrow them to what each app needs | App registrations > API permissions | 1 (P2 only) |
| Give every app at least one accountable owner, and remove guest owners | App registrations > Owners | 1 (P2 only) |
| Replace client secrets with certificates, and rotate any secret that must stay (Microsoft recommends every six months) | App registrations > Certificates & secrets | 1 (P2 only) |
| Review delegated permissions granted for every user, and revoke what isn't used | Enterprise applications > Permissions | 1 (P2 only) |
| Remove or limit the four apps that hold Global Administrator | Only the environment owner can change them | Not available to me |
| See app risk across the tenant in one place, with policies and alerts | App governance in Defender for Cloud Apps | Not in P2 (part of Microsoft 365 E5) |

**Controls:** ISO/IEC 27001:2022 A.5.15 Access control, A.5.18 Access rights, A.8.2 Privileged access rights, A.5.23 Information security for use of cloud services. COBIT 2019 DSS05.04 Manage user identity and logical access.

**Built with:** Microsoft Entra ID P2 (app registrations, enterprise applications, consent settings, sign-in logs), Microsoft Graph PowerShell SDK with app-only certificate sign-in, PowerShell 7.

*Built in my own test environment, a Microsoft Entra ID P2 test tenant (Testinggggg). hr-sync, mail-archive and team-calendar were created for this test; fin-sync and graph-reader come from Demo A. Nothing that was already in the tenant was changed.*

## Limits of this test

- Only Microsoft Graph permissions are scored. Permissions on other APIs, such as Exchange Online or SharePoint, aren't read.
- For apps registered outside this tenant, owners and credentials can't be seen, so those rules add no points. Credentials stored on an enterprise app itself, rather than on its app registration, aren't checked.
- An owner counts as an admin only if a role is assigned to them directly, active or eligible. Roles that come through a group aren't expanded.
- The points are my own simple weights, not a Microsoft score. They're written down so anyone can check or change them.
- Sign-in logs on P2 go back 30 days, the same window as the sign-in rule. Because the sign-in report lagged, the script checks the logs before giving that point.
- 46 apps already in the tenant come from other work. Their names are withheld here, but they're scored and counted.
- Screenshots 9 and 10 are from the first run. The fixed second run changed only section 4, which didn't print the first time, and the sign-in check, which lowered graph-reader's score from 2 to 1. The text output is from the second run.
- In the screenshots, the client secret value and the owners' email addresses and user names are blacked out.

## Files in this folder

| File | What it is |
| --- | --- |
| `risky-apps.ps1` | The read-only script that produced the ranking. It reads the tenant ID, app ID and certificate thumbprint from a private settings file, and writes a private copy with real app names that isn't published. |
| `risky-apps-output.txt` | The full output of the second run on 20 December 2026. |
| `screenshots/` | The 10 screenshots below. |

## Evidence, step by step

### Three apps planted for this test

**1. hr-sync has a two-year client secret.** The Certificates & secrets page of hr-sync shows one client secret, hr-sync key, which expires on 12/19/2028, and no certificates. The secret's value is blacked out.

![hr-sync has a two-year client secret](screenshots/01-hr-sync-two-year-secret.png)

**2. hr-sync is owned by Operations Coordinator.** The Owners page of hr-sync lists one owner, Operations Coordinator, a member account with the job title Operations Coordinator. The email and user name are blacked out. This owner holds no admin role, so the ranking gives hr-sync 2 points.

![hr-sync is owned by Operations Coordinator](screenshots/02-hr-sync-owner.png)

**3. mail-archive can read every mailbox.** On the API permissions page of mail-archive, Microsoft Graph Mail.Read is an application permission, described as "Read mail in all mailboxes", with the status Granted for Testinggggg.

![mail-archive can read every mailbox](screenshots/03-mail-archive-mail-read.png)

**4. mail-archive has no owner.** The Owners page of mail-archive says that no owners have been assigned to this application.

![mail-archive has no owner](screenshots/04-mail-archive-no-owner.png)

**5. team-calendar acts for every user.** team-calendar has two delegated Microsoft Graph permissions, Calendars.ReadWrite ("Have full access to user calendars") and Mail.Send ("Send mail as a user"), both Granted for Testinggggg. Because an admin granted them, they apply to every user who signs in to the app.

![team-calendar acts for every user](screenshots/05-team-calendar-delegated.png)

**6. team-calendar is owned by Chris (App Operations).** The Owners page of team-calendar lists one owner, Chris (App Operations), with the job title Application Operations. The email and user name are blacked out. This account is a Cloud Application Administrator, so the owner rule gives team-calendar no points.

![team-calendar is owned by Chris (App Operations)](screenshots/06-team-calendar-owner.png)

### What P2 shows on its own

**7. hr-sync's permissions, one app at a time.** In Enterprise applications, the Permissions page of hr-sync lists User.ReadWrite.All ("Read and write all users' full profiles"), type Application, granted through admin consent by an administrator. The portal shows this for one app at a time and doesn't compare apps.

![hr-sync's permissions, one app at a time](screenshots/07-hr-sync-enterprise-app-permissions.png)

**8. Who can consent to apps.** On the User consent settings page, "Let Microsoft manage your consent settings (Recommended)" is selected, with "Enable user consent for popular Mail clients" ticked. Section 4 of the output reports the same setting.

![Who can consent to apps](screenshots/08-user-consent-settings.png)

### Ranking every app

**9. The rules, the counts and the first two apps.** The first run of risky-apps.ps1 printed the 8 scoring rules and the counts: 49 app registrations, 13 apps with a Microsoft Graph application permission, 11 with delegated permissions for every user, and 4 that hold Global Administrator. It then lists fin-sync and hr-sync, each with 8 points and the reason for each point.

![The rules, the counts and the first two apps](screenshots/09-ranking-rules-and-top.png)

**10. The top five.** Further down the first run, managedenvironments-ar-tenant-connector-ame and ProvisioningHealthPME also score 8: each holds Global Administrator and delegated write permissions for every user, and both are registered outside the tenant. mail-archive follows with 6. The second run gave these five apps the same scores.

![The top five](screenshots/10-ranking-top-five.png)

**Sections 2, 4 and 5 of the second run (text output).** These sections are copied unchanged from risky-apps-output.txt.

```text
=== 2. What was read ===
App registrations in this tenant:                          49
Apps with a Microsoft Graph application permission:        13
Apps with delegated permissions granted for every user:    11
Apps that hold Global Administrator:                       4
App sign-in activity report:                               read
Apps with no recent sign-in in the report, checked in logs: 15 (sign-ins found in logs: 1)

=== 4. Who can consent to apps ===
User consent: Let Microsoft manage consent settings (Microsoft's recommended setting).
Policies assigned: ManagePermissionGrantsForSelf.microsoft-user-default-allow-consent-apps, ManagePermissionGrantsForSelf.microsoft-user-default-recommended
Admin consent requests (users can ask an admin to approve an app): on

=== 5. Summary ===
Apps scored: 56. Scored above 0: 50. Scored 0 (not listed): 6.
Names withheld in this output: 46. Their scores are counted above.
Highest score: 8 (fin-sync, hr-sync, managedenvironments-ar-tenant-connector-ame, ProvisioningHealthPME)
Private copy with all real names: C:\Users\PC\tenant-data\reports\risky-apps-full.csv
```
