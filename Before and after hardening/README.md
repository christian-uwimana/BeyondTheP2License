# Before and after hardening (Microsoft Entra ID P2)

*How much of what the first five projects found can P2 fix on its own, and what's left?*

**The problem:** The first five projects found a standing Global Administrator, an activation nobody had to approve, risky apps and six people with a path to Global Administrator. Fixes are easy to list; this measures what they actually change.

**What I built:** I took a snapshot and ran the read-only scripts from Counting the real admins, Ranking the risky apps and Paths to Global Admin. Then I made eight fixes in the Azure portal, each aimed at one finding and each using only features included in P2. I tested the new approval rule, ran the same scripts again, and compared the two snapshots.

## Results

- Paths to Global Administrator fell from 6 people and 1 app to 2 people and no apps. The 2 left are the accounts meant to be eligible for the role, and both now need approval to switch it on.
- Holders of Global Administrator went from 10 to 9: Chris (Standing Admin) is now eligible instead of permanent. Counting everyone who holds a takeover role, real-admins.ps1 went from 17 to 14.
- Approval held. Chris (Just-in-Time Admin) asked to activate Global Administrator at 17:45 local time; the request stayed "Pending approval" and was denied. In The change nobody flagged, the same account switched the role on alone.
- The lab apps dropped down the risk ranking: fin-sync from 8 to 2, hr-sync from 8 to 6, mail-archive from 6 to 4 and team-calendar from 3 to 0. The top score of 8 now belongs only to the environment's own apps.
- All eight fixes use features included in P2, with no extra licence or Azure cost. Judging by the times the portal shows, they were made between 17:28 and 17:45 local time.
- The snapshot comparison saw 5 of the changes. It doesn't compare eligible assignments, group or app owners, or PIM settings, so it missed two of the three fixes that closed paths. It also showed the removed Global Administrator as "(name withheld)".
- What's left is outside my reach: 4 of the environment's apps hold Global Administrator permanently, and 3 of them also have RoleManagement.ReadWrite.Directory.

## Who's who

| Name | Type | Part in this test |
| --- | --- | --- |
| Chris (Standing Admin) | User | Held Global Administrator permanently. Now eligible through PIM. |
| Chris (Just-in-Time Admin) | User | Eligible for Global Administrator. Used for the approval test. |
| Service Desk Analyst | User | Was eligible for Privileged Authentication Administrator. Now eligible for Authentication Administrator until 20 Dec 2027. |
| Operations Coordinator | User | No longer owns IT Platform Team. Still owns hr-sync. |
| Finance Analyst | User | Still owns fin-sync, which no longer holds any permission. |
| Chris (App Operations) | User | Cloud Application Administrator. Their path ran through fin-sync. |
| Uwimana Christian (Admin) | User | Application Administrator, and the second approver for Global Administrator. |
| System Administrator | User | Main admin account. First approver, and the new owner of mail-archive. |
| IT Platform Team | Group | Role-assignable group, eligible for Privileged Role Administrator. |
| fin-sync, hr-sync, mail-archive, team-calendar | Apps | Lab apps from Ranking the risky apps. |

## What each fix changed

Each fix answers a finding from an earlier project. The scores come from risky-apps.ps1.

| Fix | Answers | Before | After |
| --- | --- | --- | --- |
| Chris (Standing Admin): permanent Global Administrator made eligible | Counting the real admins | Holds the role all the time | Eligible; must activate, with approval |
| Approval required to activate Global Administrator | The change nobody flagged | Chris (Just-in-Time Admin) activated alone | The test request waited for approval and was denied |
| fin-sync: AppRoleAssignment.ReadWrite.All revoked and removed | Paths to Global Admin | Paths for fin-sync, Finance Analyst, Chris (App Operations) and Uwimana Christian (Admin); score 8 | No path; score 2 |
| Service Desk Analyst: Privileged Authentication Administrator replaced by Authentication Administrator | Paths to Global Admin | Path in 2 steps | No path |
| Operations Coordinator removed as owner of IT Platform Team | Paths to Global Admin | Path in 3 steps | No path; the group has no owners |
| team-calendar: Calendars.ReadWrite and Mail.Send for every user revoked | Ranking the risky apps | Score 3 | No grants; score 0 |
| hr-sync: 730-day client secret deleted | Ranking the risky apps | Score 8 | No credentials; score 6 |
| mail-archive: owner added, client secret deleted | Ranking the risky apps | No owner, a client secret; score 6 | Owned by System Administrator, no credentials; score 4 |

## The numbers, before and after

| Measure | Script | Before | After |
| --- | --- | --- | --- |
| Hold Global Administrator right now | real-admins.ps1 | 10 (6 people, 4 apps) | 9 (5 people, 4 apps) |
| Can become Global Administrator by any route | real-admins.ps1 | 17 | 14 |
| Can reach Global Administrator without holding it, path by path | paths-to-ga.ps1 | 6 people, 1 app | 2 people, 0 apps |
| Longest of the shortest paths | paths-to-ga.ps1 | 3 steps | 1 step |
| Holders of Privileged Authentication Administrator | paths-to-ga.ps1 | 1 | 0 |
| Apps scoring above 0 | risky-apps.ps1 | 51 | 50 |
| Apps with a Microsoft Graph application permission | risky-apps.ps1 | 14 | 13 |
| Apps with delegated permissions for every user | risky-apps.ps1 | 11 | 10 |
| Highest-scoring lab app | risky-apps.ps1 | fin-sync and hr-sync, 8 | hr-sync, 6 |
| Differences between the two snapshots | diff-snapshots.ps1 |  | 5 |

## Designed, deployed, unresolved

| Layer | What I found |
| --- | --- |
| Designed | P2 includes everything these fixes need: PIM eligibility and approval, a non-privileged role for password resets, revoking consent, and app and group ownership. None of them needs another licence. |
| Deployed | Eight fixes, made in about 17 minutes, cut the paths to Global Administrator to the 2 accounts meant to be eligible, and those now need approval. The approval held when tested. |
| Unresolved | The environment's apps still hold Global Administrator permanently, and they aren't mine to change. Approval adds a second person but doesn't remove a path. hr-sync and mail-archive keep their permissions, and an owner could add a new secret. The snapshot comparison missed most of the changes that closed paths. |

## The eight dimensions

| Dimension | What P2 offers | What I saw |
| --- | --- | --- |
| Capability | PIM eligibility and approval, Authentication Administrator, consent revocation, app and group owners. | Every fix used a feature already in P2. |
| Licensing | All of these are included in P2. | No fix needed another licence or a paid Azure service. |
| Configuration | Each fix is a setting or a few clicks in the Azure portal. | Eight fixes made between 17:28 and 17:45 local time. |
| Enforcement | PIM holds an activation until an approver acts. | The test request stayed "Pending approval" and was denied. |
| Telemetry | Directory snapshots read through Microsoft Graph. | The comparison found 5 of the changes. Eligibility, owners and PIM settings weren't compared. |
| Detection | Approvers see waiting requests under Approve requests. | The request was found and denied there. No other alert was set up. |
| Investigation | Running the same read-only scripts before and after. | Paths fell from 6 people and 1 app to 2 people and 0 apps; holders from 10 to 9; any route from 17 to 14. |
| Remediation | The fixes in this project. | Every path for people other than the two eligible accounts closed. The environment's apps were left alone. |

## Fixes

| Still to do | Where | Cost category |
| --- | --- | --- |
| Require a justification when Global Administrator is activated (it's still set to No) | PIM role settings | 1 (P2 only) |
| Remove Calendars.ReadWrite and Mail.Send from team-calendar's registration, so one click can't grant them again | App registrations | 1 (P2 only) |
| Remove User.ReadWrite.All from hr-sync and Mail.Read from mail-archive if nothing uses them, or give hr-sync an owner who is accountable for it | App registrations | 1 (P2 only) |
| Compare eligible assignments, group owners and app owners in the snapshot diff, and fix how it names role holders | diff-snapshots.ps1 | 1 (P2 only) |
| Ask the environment's owners whether their apps need Global Administrator and RoleManagement.ReadWrite.Directory | The managed environment | Not mine to change |

**Controls:** ISO/IEC 27001:2022 A.5.15 Access control, A.5.17 Authentication information, A.5.18 Access rights, A.8.2 Privileged access rights, A.8.9 Configuration management. COBIT 2019 DSS05.04 Manage user identity and logical access, DSS06.03 Manage roles, responsibilities, access privileges and levels of authority.

**Built with:** Microsoft Entra ID P2 (Privileged Identity Management, directory roles, enterprise app permissions, app registrations, groups), the Azure portal, Microsoft Graph PowerShell SDK, PowerShell 7, and the read-only scripts from the earlier projects.

*Built in my own test environment, a Microsoft Entra ID P2 test tenant (Testinggggg). Only lab accounts, apps and groups I had created were changed. The environment's own apps and accounts were left as they are.*

## Limits of this test

- One tenant, and one set of fixes measured on the same afternoon.
- The two scripts count differently. real-admins.ps1 counts everyone who holds a takeover role. paths-to-ga.ps1 counts only paths it can follow link by link through app registrations in this tenant. So Uwimana Christian (Admin) and Chris (App Operations) still count in one and not the other. Whether they could add a credential to the environment's apps, which are registered outside this tenant, wasn't tested.
- Approval doesn't show in paths-to-ga.ps1. The two eligible accounts still have a 1-step path; what changed is that a second person must agree.
- payroll-export, from The change nobody flagged, had already been deleted that morning, so the step to delete it had nothing to do. It sits in the tenant's deleted items, which keep it for 30 days.
- Chris (Standing Admin)'s Temporary Access Pass is listed before and not after. Removing it wasn't one of the fixes, and I didn't check why it's gone.
- diff-snapshots.ps1 showed the removed Global Administrator as "(name withheld)". The other two scripts show it was Chris (Standing Admin). This was the first time that part of the script met a role change.
- There's no screenshot of the after run of paths-to-ga.ps1. Its output is in paths-to-ga-after.txt and at the end of this page.
- In the screenshots and text files, the tenant's domain is blacked out or replaced with █ characters.

## Files in this folder

| File | What it is |
| --- | --- |
| `real-admins-before.txt` | Output of real-admins.ps1 before the fixes. The domain in user names is replaced with █. |
| `real-admins-after.txt` | The same, after the fixes. |
| `risky-apps-before.txt` | Output of risky-apps.ps1 before the fixes. Apps from other work are shown as "Other app N". |
| `risky-apps-after.txt` | The same, after the fixes. |
| `paths-to-ga-before.txt` | Output of paths-to-ga.ps1 before the fixes. |
| `paths-to-ga-after.txt` | The same, after the fixes. |
| `diff-hardening.txt` | Output of diff-snapshots.ps1, comparing the snapshots taken before and after. |
| `screenshots/` | The 17 screenshots below. |

The scripts themselves are in the earlier folders: real-admins.ps1 and snapshot.ps1 in [Counting the real admins](../Counting%20the%20real%20admins/), risky-apps.ps1 in [Ranking the risky apps](../Ranking%20the%20risky%20apps/), paths-to-ga.ps1 in [Paths to Global Admin](../Paths%20to%20Global%20Admin/), and diff-snapshots.ps1 in [The change nobody flagged](../The%20change%20nobody%20flagged/). All of them only read from the tenant.

## Evidence, step by step

### Before the fixes

**1. Paths before the fixes.** paths-to-ga.ps1 finds 6 people and 1 app that can reach Global Administrator without holding it, the same as in Paths to Global Admin: Chris (Just-in-Time Admin) in 1 step, Finance Analyst and Service Desk Analyst in 2, and Chris (App Operations), Operations Coordinator and Uwimana Christian (Admin) in 3. Four of the paths run through fin-sync. 10 identities hold Global Administrator.

![Paths before the fixes](screenshots/01-paths-before.png)

**2. Global Administrators and how they sign in, before.** real-admins.ps1 shows that no group holds Global Administrator, and lists how each Global Administrator can sign in. Chris (Standing Admin) has a passkey and a Temporary Access Pass; ms-breakglass and emergency1 have no method registered. The Conditional Access list below wasn't touched by this project. The domain in each user name is blacked out.

![Global Administrators and how they sign in, before](screenshots/02-real-admins-before-sign-in.png)

**3. Takeover roles and apps, before.** Section 6 lists IT Platform Team (eligible for Privileged Role Administrator), Service Desk Analyst (eligible for Privileged Authentication Administrator), Uwimana Christian (Admin) and Chris (App Operations). Section 7 lists fin-sync with AppRoleAssignment.ReadWrite.All and three of the environment's apps with RoleManagement.ReadWrite.Directory. The summary counts 10 holders and 17 identities that can become Global Administrator by any route.

![Takeover roles and apps, before](screenshots/03-real-admins-before-roles.png)

### The fixes

**4. Chris (Standing Admin) is now eligible.** On Global Administrator's Eligible assignments tab in PIM, Chris (Standing Admin) is listed from 12/20/2026 5:28:10 PM, permanently, next to Chris (Just-in-Time Admin). The permanent active assignment was removed; the after run of real-admins.ps1 counts one person fewer holding the role.

![Chris (Standing Admin) is now eligible](screenshots/04-standing-admin-now-eligible.png)

**5. Activation now needs approval.** Global Administrator's role settings show Require approval to activate: Yes, with 2 approvers, System Administrator and Uwimana Christian (Admin). Activation lasts up to 4 hours and needs Azure MFA. A justification still isn't required.

![Activation now needs approval](screenshots/05-approval-required.png)

**6. fin-sync requests no permissions.** fin-sync's API permissions page shows No permissions added, and Grant admin consent is greyed out.

![fin-sync requests no permissions](screenshots/06-fin-sync-no-permissions-requested.png)

**7. fin-sync holds no permissions.** On fin-sync's Permissions page under Enterprise applications, the Admin consent tab shows No admin consented permissions found for the application.

![fin-sync holds no permissions](screenshots/07-fin-sync-no-permissions-granted.png)

**8. Service Desk Analyst moved to Authentication Administrator.** Authentication Administrator's Eligible assignments tab lists Service Desk Analyst from 12/20/2026 5:37:57 PM to 12/20/2027 5:37:15 PM. The Privileged Authentication Administrator assignment was removed; the after run of paths-to-ga.ps1 counts no holders of that role.

![Service Desk Analyst moved to Authentication Administrator](screenshots/08-service-desk-auth-admin.png)

**9. IT Platform Team has no owners.** The Owners page of IT Platform Team shows 0 group owners found. Only Global Administrators and Privileged Role Administrators can now manage its members.

![IT Platform Team has no owners](screenshots/09-it-platform-team-no-owners.png)

**10. team-calendar's grants revoked.** team-calendar's Admin consent tab shows No admin consented permissions found for the application. Unlike on fin-sync, Grant admin consent is still available, which suggests the registration still asks for the permissions.

![team-calendar's grants revoked](screenshots/10-team-calendar-no-grants.png)

**11. mail-archive has an owner.** mail-archive's Owners page lists System Administrator. System Administrator already holds Global Administrator, so owning the app adds no new path.

![mail-archive has an owner](screenshots/11-mail-archive-owner.png)

**12. hr-sync has no credentials.** hr-sync's Certificates & secrets page shows Certificates (0), Client secrets (0) and Federated credentials (0). The 730-day secret is gone.

![hr-sync has no credentials](screenshots/12-hr-sync-no-secrets.png)

### Testing the approval

**13. The activation request waits for approval.** Signed in as Chris (Just-in-Time Admin), Pending requests shows a Global Administrator request with the reason "Demo F approval test", made at 12/20/2026 5:45:14 PM, with the status Pending approval.

![The activation request waits for approval](screenshots/13-activation-pending-approval.png)

**14. The request denied.** Signed in as System Administrator, on Approve requests, the notification reads "Denying: Request(s) denied successfully". The role never became active.

![The request denied](screenshots/14-activation-denied.png)

### After the fixes

**15. Global Administrators and how they sign in, after.** The after run lists the same accounts. Chris (Standing Admin) now shows only a passkey; the Temporary Access Pass listed before is gone, which wasn't one of the fixes. The Conditional Access list is unchanged.

![Global Administrators and how they sign in, after](screenshots/15-real-admins-after-sign-in.png)

**16. Takeover roles and apps, after.** Section 6 no longer lists Service Desk Analyst, section 7 no longer lists fin-sync, and section 8 no longer lists Finance Analyst. The summary counts 9 holders (5 people, 4 apps) and 14 identities that can become Global Administrator by any route.

![Takeover roles and apps, after](screenshots/16-real-admins-after-roles.png)

**17. What the snapshots show changed.** diff-snapshots.ps1 finds 5 differences: the client secrets of hr-sync and mail-archive removed, fin-sync's AppRoleAssignment.ReadWrite.All removed, team-calendar's Calendars.ReadWrite and Mail.Send for every user removed, and one Global Administrator assignment removed, shown as "(name withheld)".

![What the snapshots show changed](screenshots/17-diff-before-after.png)

**Paths after the fixes (text output).** Sections 3 to 6 of paths-to-ga-after.txt, copied unchanged. There is no screenshot of this run.

```text
=== 3. People who can reach Global Administrator without holding it ===

Chris (Just-in-Time Admin)  (1 step)
    Chris (Just-in-Time Admin)  --is eligible through PIM for-->  Global Administrator

Chris (Standing Admin)  (1 step)
    Chris (Standing Admin)  --is eligible through PIM for-->  Global Administrator

=== 4. Apps that can reach Global Administrator without holding it ===
None.

=== 5. Checked, and no path found within 4 steps ===
Lab accounts and apps with no path: Chris (App Operations), fin-sync, Finance Analyst, graph-reader, hr-sync, mail-archive, Operations Coordinator, team-calendar, Uwimana Christian (Admin)
Other identities with links but no path: 3

=== 6. Summary ===
Hold Global Administrator right now: 9
Can reach it without holding it, each counted once: 2 people and 0 apps
Shortest path: 1 step(s). Longest shortest path: 1 steps (search limit 4).
```
