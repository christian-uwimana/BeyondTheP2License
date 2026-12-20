# Counting the real admins (Microsoft Entra ID P2)

*How many identities can really become Global Administrator?*

**The problem:** Most reviews of admin access count the names on the Global Administrator role. That count misses people who can switch the role on through PIM, people whose role lets them take over an admin, and apps that can grant themselves the role.

**What I built:** A read-only PowerShell script, real-admins.ps1, that signs in as an app with a certificate and five read permissions, then counts every route to Global Administrator in one run: permanent holders, PIM-eligible users, group members, sign-in methods, Conditional Access coverage, roles that lead to Global Administrator, apps with dangerous Microsoft Graph permissions, and the owners of those apps. I planted a few realistic weak spots with lab accounts. Apart from the registration exception noted under Limits, I didn't change anything that was already in the tenant.

## Results

- 10 identities hold Global Administrator permanently: 6 user accounts and 4 apps. None of the 10 assignments has an end date.
- 16 identities can become Global Administrator by some route, each counted once. 8 of them were created for this test; the other 8 were already in the tenant.
- 3 of the 4 apps that hold Global Administrator also hold RoleManagement.ReadWrite.Directory, so they could assign the role to anyone.
- Privileged Authentication Administrator can be switched on for 4 hours with Azure MFA only: no reason, no ticket and no approval.
- fin-sync can grant itself any Microsoft Graph permission. Its only owner is Finance Analyst, a lab account that holds none of the admin roles the count checks.
- Two existing emergency-type accounts, NotForUseBreakGlass and emergency1, showed no registered MFA method in the registration report.
- Of 22 Conditional Access policies, 4 are enabled, and all 4 are the managed environment's own "for Microsoft partners and vendors" policies. The policy written to require phishing-resistant MFA for admins is report-only.

## Who's who

| Name | Type | Part in this test |
| --- | --- | --- |
| System Administrator | User | Main admin account. Permanent Global Administrator. Already in the tenant. |
| Chris (Standing Admin) | User | Lab account. Permanent Global Administrator. |
| Chris (Just-in-Time Admin) | User | Lab account. Eligible for Global Administrator through PIM. |
| Chris (App Operations) | User | Lab account. Cloud Application Administrator, active. |
| Service Desk Analyst | User | Lab account. Eligible for Privileged Authentication Administrator, no approval needed. |
| Finance Analyst | User | Lab account, created with no admin role. Owner of fin-sync. |
| Emergency Access 01 and 02 | User | Lab emergency accounts. Permanent Global Administrator, device-bound passkeys. |
| Uwimana Christian (Admin) | User | My own admin account. Application Administrator, active. Already in the tenant. |
| NotForUseBreakGlass, emergency1 | User | Emergency-type accounts already in the tenant. Permanent Global Administrator. |
| graph-reader | App | Lab app used by the script. Certificate sign-in, five read-only permissions. |
| fin-sync | App | Lab app planted for this test. Holds AppRoleAssignment.ReadWrite.All. |
| ProvisioningHealthPME, managedenvironments-ar-tenant-connector-ame, MCAPSGov-AutomationApp, MCAPSGovernance-AutomationApp | App | Already in the tenant and owned by the managed environment. Out of scope for changes. |

## The routes counted

| Route to Global Administrator | Who the script found | Count |
| --- | --- | --- |
| Holds it now (permanent) | 6 user accounts and 4 apps | 10 |
| Eligible to switch it on through PIM | Chris (Just-in-Time Admin) | 1 |
| Member of a group that holds it | None | 0 |
| Holds a role that leads to it, directly or by acting as an app | Service Desk Analyst (Privileged Authentication Administrator, eligible); Uwimana Christian (Admin) (Application Administrator); Chris (App Operations) (Cloud Application Administrator) | 3 |
| App with a Graph permission that leads to it, not already counted | fin-sync (AppRoleAssignment.ReadWrite.All) | 1 |
| Owner of such an app | Finance Analyst | 1 |
| Total, each identity counted once |  | 16 |

## Designed, deployed, unresolved

| Layer | What I found |
| --- | --- |
| Designed | P2 gives the tools to keep admins few and temporary: PIM with approval and time limits, role-based Conditional Access, authentication strengths, and Graph APIs that show every assignment. |
| Deployed | In this tenant, all 10 Global Administrator assignments are permanent. Privileged Authentication Administrator switches on without approval. The baseline Conditional Access policies exist but are report-only, and the only enforced ones belong to the managed environment. |
| Unresolved | PIM's Discovery and insights (preview) lists who holds privileged roles, including apps, but nothing in P2 that I used joins them into routes. It doesn't link a role that can reset an admin's sign-in methods, an app permission such as AppRoleAssignment.ReadWrite.All, or an app's owner to Global Administrator. And Conditional Access can't cover the four apps that hold Global Administrator, even with Workload ID Premium, because it only applies to single-tenant apps registered in this tenant. |

## The eight dimensions

| Dimension | What P2 offers | What I saw |
| --- | --- | --- |
| Capability | PIM, role assignments, Conditional Access and Graph APIs. | PIM's Discovery and insights lists privileged role holders. Counting the indirect routes took a custom script. |
| Licensing | P2 includes PIM and Conditional Access for users. Conditional Access for apps needs Workload ID Premium, at $3 per workload identity per month. | Even Workload ID Premium wouldn't cover the 4 apps with Global Administrator. It only applies to single-tenant apps registered in the tenant, and these are registered outside it. |
| Configuration | Per-role PIM settings: duration, MFA, reason, ticket, approval. | Privileged Authentication Administrator: 4 hours, Azure MFA only, no approval. |
| Enforcement | Conditional Access policies, report-only first. | The baseline policies are report-only; only environment-owned policies are enabled. |
| Telemetry | Role assignment data, the sign-in method registration report, audit logs. | The registration report showed the new passkeys and the accounts with none. |
| Detection | PIM alerts, such as too many Global Administrators. | Not tested here. Demo B looks at detection. |
| Investigation | Graph queries over roles, permissions and owners. | One read-only run answered the question. |
| Remediation | Eligible instead of permanent roles, approval, phishing-resistant MFA, removing app permissions. | Planned and measured in Demo F, Before and after hardening. |

## Fixes

| Fix | Where | Cost category |
| --- | --- | --- |
| Make Chris (Standing Admin) eligible instead of permanent | PIM | 1 (P2 only) |
| Require a reason, a ticket and approval to switch on Global Administrator and Privileged Authentication Administrator | PIM role settings | 1 (P2 only) |
| Require phishing-resistant MFA for admin roles | Conditional Access | 1 (P2 only) |
| Remove AppRoleAssignment.ReadWrite.All from fin-sync, and give powerful apps admin owners | App registrations | 1 (P2 only) |
| Limit the four apps that hold Global Administrator | Only the environment owner can change them. Conditional Access for workload identities doesn't apply to apps registered outside the tenant, even with Workload ID Premium. | Not available to me |
| Make sure every emergency account has a phishing-resistant method | NotForUseBreakGlass: report to the environment owner. emergency1: find its owner, then add a passkey or retire it. | 1 (P2 only) |

**Controls:** ISO/IEC 27001:2022 A.5.15 Access control, A.5.18 Access rights, A.8.2 Privileged access rights, A.8.5 Secure authentication. COBIT 2019 DSS05.04 Manage user identity and logical access.

**Built with:** Microsoft Entra ID P2 (Privileged Identity Management, Conditional Access), Microsoft Graph PowerShell SDK with app-only certificate sign-in, PowerShell 7.

*Built in my own test environment, a Microsoft Entra ID P2 test tenant (Testinggggg). The lab accounts and apps were created for this test. Apart from the registration exception noted under Limits, nothing that was already in the tenant was changed.*

## Limits of this test

- This is a small lab. The count reads directory role assignments and Microsoft Graph application permissions. It doesn't cover Azure subscription roles, delegated permissions, or admin roles inside Exchange or SharePoint. It also doesn't check custom roles or the owners of role-assignable groups.
- Microsoft says the sign-in method registration report updates for most users within 36 hours, so very recent changes can be missing from section 4.
- The tenant also holds Microsoft Entra Suite licences. Only P2 features were used.
- When this ran, the two "Security info registration for Microsoft partners and vendors" policies were in report-only under an approved exception for this testing.
- Four apps and the NotForUseBreakGlass account belong to the managed environment, so they were counted but not changed.
- In the screenshots and in real-admins-output.txt, the tenant's domain is blacked out.

## Files in this folder

| File | What it is |
| --- | --- |
| `real-admins.ps1` | The read-only script that produced the count. It reads the tenant ID, app ID and certificate thumbprint from a private settings file that isn't published. |
| `snapshot.ps1` | A daily read-only snapshot of roles, policies and apps, used by later demos. |
| `real-admins-output.txt` | The full output of the run on 19 December 2026. |
| `screenshots/` | The 7 screenshots below. |

## Evidence, step by step

### Setting up a read-only view

**1. Read-only app connected with a certificate.** PowerShell exported the graph-reader certificate to the tenant-data folder at 3:28 PM on 19 December 2026 and printed its thumbprint. Connect-MgGraph then signed in as graph-reader with AuthType AppOnly and read-only scopes, including RoleManagement.Read.Directory, Directory.Read.All, IdentityRiskEvent.Read.All and AuditLog.Read.All. A test read returned five user names.

![Read-only app connected with a certificate](screenshots/01-graph-reader-connected.png)

### Emergency access

**2. Emergency Access 01 signed in.** The Azure portal shows the Testinggggg overview, and the account menu shows ea.01 signed in. The domain is blacked out. Section 4 of the count (shot 6) shows this account has a device-bound passkey.

![Emergency Access 01 signed in](screenshots/02-emergency-access-01-signed-in.png)

**3. Emergency Access 02 signed in.** In an InPrivate window, ea.02 is signed in to the Microsoft Entra ID overview. The page shows tenant Testinggggg (ID 05153353-85ec-4c61-8bd6-6819cdf3789a) with a Microsoft Entra ID P2 licence, 107 users, 67 groups, 45 applications and 4 devices. The primary domain and the domain in the account menu are blacked out.

![Emergency Access 02 signed in](screenshots/03-emergency-access-02-signed-in.png)

### Two weak spots planted for this test

**4. Privileged Authentication Administrator activation settings.** In Privileged Identity Management, the role setting for Privileged Authentication Administrator allows activation for up to 4 hours with Azure MFA, and requires no justification, no ticket and no approval (Approvers: None). Section 6 of the count shows Service Desk Analyst is eligible for this role.

![Privileged Authentication Administrator activation settings](screenshots/04-privileged-auth-admin-activation-settings.png)

**5. fin-sync is owned by Finance Analyst.** The Owners page of the fin-sync app registration lists one owner: Finance Analyst, a member account with the job title Finance Analyst. The email and user name are blacked out. Finance Analyst doesn't appear in any admin role in sections 1, 2 or 6 of the count.

![fin-sync is owned by Finance Analyst](screenshots/05-fin-sync-owner.png)

### Counting who can become Global Administrator

**6. The count, sections 1 to 4.** PowerShell 7 ran real-admins.ps1 and saved the output to real-admins-output.txt. Section 1 lists 10 permanent Global Administrators: six user accounts and four service principals. Section 2 shows Chris (Just-in-Time Admin) as eligible, section 3 finds no group holding the role, and section 4 shows that ms-breakglass and emergency1 have no MFA method registered, while the other five admins have a device-bound passkey. The domain in the sign-in names is blacked out.

![The count, sections 1 to 4](screenshots/06-count-sections-1-to-4.png)

**7. The count, section 5: Conditional Access.** Section 5 lists the tenant's Conditional Access policies. 20 of the 22 are visible here, and the full list is in real-admins-output.txt. Only policies whose names end in "for Microsoft partners and vendors", which belong to the managed environment, are enabled. The five baseline policies, including 5 Admins - Require phishing-resistant MFA, are report-only, so they block nothing.

![The count, section 5: Conditional Access](screenshots/07-count-section-5-conditional-access.png)

**Sections 6 to 9 of the count (text output).** These sections are copied unchanged from real-admins-output.txt.

```text
=== 6. Roles that can create or take over a Global Administrator ===

Role                                    How      Who                       Type
----                                    ---      ---                       ----
Privileged Authentication Administrator eligible Service Desk Analyst      user
Application Administrator               active   Uwimana Christian (Admin) user
Cloud Application Administrator         active   Chris (App Operations)    user


=== 7. Apps that can make themselves Global Administrator ===

App                                         Permission
---                                         ----------
ProvisioningHealthPME                       RoleManagement.ReadWrite.Directory
managedenvironments-ar-tenant-connector-ame RoleManagement.ReadWrite.Directory
MCAPSGov-AutomationApp                      RoleManagement.ReadWrite.Directory
fin-sync                                    AppRoleAssignment.ReadWrite.All


=== 8. Who owns those apps (an owner can act as the app) ===
ProvisioningHealthPME: registered outside this tenant, owners not visible here
managedenvironments-ar-tenant-connector-ame: registered outside this tenant, owners not visible here
fin-sync: Finance Analyst
MCAPSGov-AutomationApp: registered outside this tenant, owners not visible here

=== 9. Summary ===
Hold Global Administrator right now: 10 (people: 6, apps: 4)
Can become Global Administrator by any route above, each counted once: 16
```
