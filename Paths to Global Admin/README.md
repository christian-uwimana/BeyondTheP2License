# Paths to Global Admin (Microsoft Entra ID P2)

*Which chains of ordinary links lead an account or an app to Global Administrator?*

**The problem:** Each link in a tenant can look harmless on its own: someone owns an app, a group is eligible for a role, a help desk role can reset sign-in methods. The portal shows these links on separate pages, so a chain that ends at Global Administrator is easy to miss.

**What I built:** A read-only PowerShell script, paths-to-ga.ps1, that signs in as graph-reader with a certificate, reads roles, PIM eligibility, group owners and members, app owners and Microsoft Graph permissions, joins them into one map of 128 links, and finds the shortest chain from each identity to Global Administrator. I planted one new path through a role-assignable group, and proved two links from the user's own side without using them.

## Results

- 6 people and 1 app can reach Global Administrator without holding it. Every path is 3 steps or fewer.
- 3 of the 6 people get there through one app, fin-sync: Finance Analyst as its owner, and Chris (App Operations) and Uwimana Christian (Admin) through roles that can add credentials to any app. Removing one permission from fin-sync breaks all three.
- Operations Coordinator, who holds no admin role, is 3 steps away by owning IT Platform Team, a role-assignable group that is eligible for Privileged Role Administrator. Signed in as Operations Coordinator, the Add members panel opened with 219 directory objects to choose from. No one was added.
- Service Desk Analyst is 2 steps away. Their own PIM page shows an Activate link for Privileged Authentication Administrator, a role that can reset any Global Administrator's password and sign-in methods. Activate wasn't clicked.
- The owner of IT Platform Team doesn't appear on the PIM assignments page. Only the group does.
- hr-sync, mail-archive, team-calendar and graph-reader hold strong or read-only permissions, but none of them leads to Global Administrator.

## Every path found

The shortest path for each identity. Blue boxes are people, amber boxes are roles, the purple box is a group and the green box is an app.

![Every path found](paths-diagram.png)

## Who's who

| Name | Type | Part in this test |
| --- | --- | --- |
| Operations Coordinator | User | Lab account with no admin role. Owner of IT Platform Team, and of hr-sync from Demo C. |
| IT Platform Team | Group | Created for this test. Role-assignable, no members, eligible for Privileged Role Administrator until 20 December 2027. |
| Service Desk Analyst | User | Lab account. Eligible for Privileged Authentication Administrator, activation without approval. |
| Finance Analyst | User | Lab account with no admin role. Owner of fin-sync. |
| Chris (App Operations) | User | Lab account. Cloud Application Administrator, active. |
| Uwimana Christian (Admin) | User | My own admin account. Application Administrator, active. |
| Chris (Just-in-Time Admin) | User | Lab account. Eligible for Global Administrator through PIM. |
| fin-sync | App | Lab app from Demo A. Holds AppRoleAssignment.ReadWrite.All. |
| graph-reader | App | Lab app the script signs in as. Certificate sign-in, five read-only permissions. |
| hr-sync, mail-archive, team-calendar | App | Lab apps from Demo C. No path to Global Administrator. |
| Other user, group or app N | Any | Objects already in the tenant from other work. Names withheld. |

## The links the script follows

| Link | Why it leads on |
| --- | --- |
| Holds, or is eligible through PIM for, a role | Only tenant-wide assignments of five roles: Global Administrator, Privileged Role Administrator, Privileged Authentication Administrator, Application Administrator and Cloud Application Administrator |
| Privileged Role Administrator | Can assign Global Administrator to anyone |
| Privileged Authentication Administrator | Can reset the password and sign-in methods of any Global Administrator |
| Application or Cloud Application Administrator | Can add credentials to any app registration, then act as that app |
| Owns an app registration | Can add credentials to it, then act as that app |
| App has RoleManagement.ReadWrite.Directory | Can assign Global Administrator |
| App has AppRoleAssignment.ReadWrite.All | Can grant itself RoleManagement.ReadWrite.Directory |
| App has Application.ReadWrite.All | Can add credentials to any other app registration |
| Member or owner of a group that holds one of the roles | Members get the role; owners can add anyone, including themselves |

## The paths found, and where to cut each one

| Who | Steps | Path | Weakest link |
| --- | --- | --- | --- |
| Chris (Just-in-Time Admin) | 1 | Eligible for Global Administrator | Require approval to activate |
| Finance Analyst | 2 | Owns fin-sync, which has AppRoleAssignment.ReadWrite.All | Remove that permission from fin-sync |
| Service Desk Analyst | 2 | Eligible for Privileged Authentication Administrator, which can reset any Global Administrator | Require approval, or use Authentication Administrator |
| Chris (App Operations) | 3 | Holds Cloud Application Administrator, which can add credentials to fin-sync | Remove the permission from fin-sync |
| Uwimana Christian (Admin) | 3 | Holds Application Administrator, which can add credentials to fin-sync | Remove the permission from fin-sync |
| Operations Coordinator | 3 | Owns IT Platform Team, which is eligible for Privileged Role Administrator | Remove Operations Coordinator as owner |
| fin-sync (app) | 1 | Has AppRoleAssignment.ReadWrite.All | Remove the permission |

## Designed, deployed, unresolved

| Layer | What I found |
| --- | --- |
| Designed | P2 gives PIM, so roles can be eligible and need approval; role-assignable groups, whose membership only Global Administrators, Privileged Role Administrators or the group's owners can change; and Graph APIs that expose every role, owner and permission. |
| Deployed | In this tenant, 6 people and 1 app can reach Global Administrator without holding it. Three of the people pass through one app, one passes through a group owned by an account with no admin role, and one through a role that activates without approval. |
| Unresolved | Nothing in P2 that I used joins these links into chains. Owners, eligibility and permissions sit on separate portal pages, and the owner of a role-assignable group never appears on the role's assignment page, even though that owner can add anyone to the group. |

## The eight dimensions

| Dimension | What P2 offers | What I saw |
| --- | --- | --- |
| Capability | PIM, role-assignable groups, and Graph APIs for roles, owners and permissions. | Finding the chains took a custom script that followed 128 links. |
| Licensing | Role-assignable groups need P1 or P2; PIM needs P2. | Everything used is included in P2. |
| Configuration | PIM settings per role: duration, MFA, justification, approval. | Privileged Authentication Administrator activates with MFA only and no approval (Demo A). IT Platform Team is eligible for Privileged Role Administrator until 20 December 2027. |
| Enforcement | Only Global Administrators, Privileged Role Administrators or a role-assignable group's owners can change its membership. | That rule makes the owner the weak point: an account with no admin role can add itself. |
| Telemetry | Audit logs record membership changes and PIM activations. | Not tested here. Demo B looks at the audit trail. |
| Detection | PIM alerts. | Not tested here. |
| Investigation | Graph queries over roles, eligibility, groups, owners and permissions. | One read-only run found 7 identities with a path and showed every link. |
| Remediation | Remove owners and permissions, require approval, scope app admin roles. | Planned and measured in Demo F, Before and after hardening. |

## Fixes

| Fix | Where | Cost category |
| --- | --- | --- |
| Remove AppRoleAssignment.ReadWrite.All from fin-sync. This one change breaks 4 of the 7 paths. | App registrations > API permissions | 1 (P2 only) |
| Remove Operations Coordinator as owner of IT Platform Team, and let only admins own role-assignable groups | Groups > Owners | 1 (P2 only) |
| Require approval to activate Global Administrator, Privileged Role Administrator and Privileged Authentication Administrator | PIM role settings | 1 (P2 only) |
| If the service desk only resets ordinary users, give it Authentication Administrator, which can't reset admins | Roles and administrators | 1 (P2 only) |
| Replace tenant-wide Application and Cloud Application Administrator with custom roles scoped to the apps each person manages | Roles and administrators > custom roles | 1 (P2 only) |
| Review owners and eligible members of role-assignable groups on a schedule | Access reviews | 1 (P2 only) |

**Controls:** ISO/IEC 27001:2022 A.5.3 Segregation of duties, A.5.15 Access control, A.5.18 Access rights, A.8.2 Privileged access rights. COBIT 2019 DSS05.04 Manage user identity and logical access, DSS06.03 Manage roles, responsibilities, access privileges and levels of authority.

**Built with:** Microsoft Entra ID P2 (Privileged Identity Management, role-assignable groups), Microsoft Graph PowerShell SDK with app-only certificate sign-in, PowerShell 7, Graphviz for the diagram.

*Built in my own test environment, a Microsoft Entra ID P2 test tenant (Testinggggg). IT Platform Team was created for this test; the other lab accounts and apps come from Demos A and C. Nothing that was already in the tenant was changed. Every link was shown to exist, and none was used.*

## Limits of this test

- The script follows five roles. Other roles that can also lead to Global Administrator, such as Partner Tier2 Support, aren't followed.
- Only tenant-wide role assignments are followed. Assignments scoped to an administrative unit are skipped.
- The two app admin roles are linked only to app registrations in this tenant. Credentials on the service principals of apps registered elsewhere, such as the four environment apps, aren't modelled.
- PIM for Groups (eligible membership or ownership), delegated permissions and Azure subscription roles aren't followed.
- Only the shortest path for each identity is shown, within 4 steps. Longer or second paths may exist.
- Nothing was used. In screenshot 4, Activate wasn't clicked; in screenshot 5, no one was selected.
- 3 other identities have links but no path. Their names are withheld.
- In the screenshots, the tenant's domain is blacked out. In screenshot 5, the names and details of other directory objects are blacked out too.

## Files in this folder

| File | What it is |
| --- | --- |
| `paths-to-ga.ps1` | The read-only script that found the paths. It reads the tenant ID, app ID and certificate thumbprint from a private settings file that isn't published. |
| `paths-to-ga-output.txt` | The full output of the run on 20 December 2026. |
| `paths-diagram.png` | The diagram of every path found. |
| `screenshots/` | The 8 screenshots below. |

## Evidence, step by step

### A path planted through a group

**1. IT Platform Team can hold admin roles.** The Properties page of IT Platform Team shows a Security group with Assigned membership and the description Platform engineers. "Microsoft Entra roles can be assigned to the group" is set to Yes and greyed out, because it can only be chosen when a group is created.

![IT Platform Team can hold admin roles](screenshots/01-it-platform-team-role-assignable.png)

**2. Its only owner is Operations Coordinator.** The Owners page finds one group owner: Operations Coordinator, a member user. The email address is blacked out.

![Its only owner is Operations Coordinator](screenshots/02-it-platform-team-owner.png)

**3. Who is eligible for which role.** In Privileged Identity Management, the Eligible Assignments tab lists four direct assignments: Chris (Just-in-Time Admin) for Global Administrator, permanently; Uwimana Christian (Admin) for User Administrator until 4/24/2027; IT Platform Team for Privileged Role Administrator from 12/20/2026 until 12/20/2027; and Service Desk Analyst for Privileged Authentication Administrator until 11/9/2027. The group appears here; its owner doesn't. Sign-in names are blacked out.

![Who is eligible for which role](screenshots/03-pim-eligible-assignments.png)

### Two links seen from the user's side

**4. Service Desk Analyst can switch on Privileged Authentication Administrator.** Signed in as sd.analyst, the My roles page lists Privileged Authentication Administrator as an eligible assignment, ending 11/9/2027, with Activate and Extend links. Activate wasn't clicked. The domain in the account menu is blacked out.

![Service Desk Analyst can switch on Privileged Authentication Administrator](screenshots/04-service-desk-analyst-activate-link.png)

**5. Operations Coordinator can add members to IT Platform Team.** Signed in as ops.coord, the Members page of IT Platform Team shows no members, and the Add members panel is open with 219 results to choose from and nothing selected. No one was added. The names and details of other directory objects, and the domain in the account menu, are blacked out.

![Operations Coordinator can add members to IT Platform Team](screenshots/05-ops-coord-add-members-panel.png)

### Finding every path

**6. The links followed and what was read.** paths-to-ga.ps1 lists the links it follows, then what it read: 11 holders of Global Administrator (active or eligible), 1 each of Privileged Role Administrator, Privileged Authentication Administrator, Application Administrator and Cloud Application Administrator, 1 group holding one of these roles, 49 app registrations, 12 owner links, 4 Graph permissions that lead on, and 128 links in total.

![The links followed and what was read](screenshots/06-paths-sections-1-2.png)

**7. Paths for the first five people.** Section 3 shows each person's shortest path: Chris (Just-in-Time Admin) in 1 step, Finance Analyst and Service Desk Analyst in 2, and Chris (App Operations) and Operations Coordinator in 3.

![Paths for the first five people](screenshots/07-paths-section-3-people.png)

**8. The last path, the app, and the summary.** Uwimana Christian (Admin) reaches Global Administrator in 3 steps through Application Administrator and fin-sync. Section 4 shows fin-sync itself in 1 step. Section 5 finds no path for graph-reader, hr-sync, mail-archive or team-calendar. The summary: 10 hold Global Administrator now, and 6 people and 1 app can reach it without holding it.

![The last path, the app, and the summary](screenshots/08-paths-sections-3-to-6.png)

**Sections 4 to 6 (text output).** These sections are copied unchanged from paths-to-ga-output.txt.

```text
=== 4. Apps that can reach Global Administrator without holding it ===

fin-sync  (1 step)
    fin-sync  --has AppRoleAssignment.ReadWrite.All, so can grant itself RoleManagement.ReadWrite.Directory and assign-->  Global Administrator

=== 5. Checked, and no path found within 4 steps ===
Lab accounts and apps with no path: graph-reader, hr-sync, mail-archive, team-calendar
Other identities with links but no path: 3

=== 6. Summary ===
Hold Global Administrator right now: 10
Can reach it without holding it, each counted once: 6 people and 1 apps
Shortest path: 1 step(s). Longest shortest path: 3 steps (search limit 4).
```
