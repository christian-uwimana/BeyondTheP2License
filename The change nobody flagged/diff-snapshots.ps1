# diff-snapshots.ps1
# Question: what changed between two snapshots of the tenant?
# Read-only: compares two snapshot folders, and reads Microsoft Graph only to turn IDs into names.
param([Parameter(Mandatory)][string]$Before, [Parameter(Mandatory)][string]$After)

. "$HOME\tenant-data\config.ps1"
Connect-MgGraph -TenantId $tenantId -ClientId $appId -CertificateThumbprint $thumb -NoWelcome

# Names shown: lab accounts, lab apps and groups, and the managed environment's apps. Anything else is withheld.
$showNames = 'graph-reader','fin-sync','hr-sync','mail-archive','team-calendar','payroll-export','IT Platform Team',
             'ProvisioningHealthPME','managedenvironments-ar-tenant-connector-ame','MCAPSGov-AutomationApp','MCAPSGovernance-AutomationApp',
             'System Administrator','Chris (Standing Admin)','Chris (Just-in-Time Admin)','Chris (App Operations)','Service Desk Analyst',
             'Finance Analyst','Operations Coordinator','Emergency Access 01','Emergency Access 02','Uwimana Christian (Admin)',
             'NotForUseBreakGlass','emergency1'
function Get-Shown($name) { if ($name -in $showNames) { $name } else { '(name withheld)' } }
function Read-Snap($folder, $file) {
  $p = Join-Path $folder $file
  if (Test-Path $p) { @(Get-Content $p -Raw | ConvertFrom-Json) } else { Write-Warning "Missing: $p"; @() }
}
function Compare-ById($old, $new) {
  $o = @{}; foreach ($x in $old) { $o[$x.Id] = $x }
  $n = @{}; foreach ($x in $new) { $n[$x.Id] = $x }
  [pscustomobject]@{
    Added   = @($new | Where-Object { -not $o.ContainsKey($_.Id) })
    Removed = @($old | Where-Object { -not $n.ContainsKey($_.Id) })
    Both    = @($new | Where-Object { $o.ContainsKey($_.Id) } | ForEach-Object { [pscustomobject]@{ Old = $o[$_.Id]; New = $_ } })
  }
}
function Get-Day($d) { if (-not $d) { 'none' } elseif ($d -is [datetime]) { $d.ToString('yyyy-MM-dd') } else { "$d".Substring(0, [math]::Min(10, "$d".Length)) } }
$total = 0
function Say($text) { "  $text"; $script:total++ }

# Names for Graph permissions and roles
$graph = Get-MgServicePrincipal -Filter "appId eq '00000003-0000-0000-c000-000000000000'"
$permName = @{}; foreach ($r in $graph.AppRoles) { $permName[$r.Id.ToString()] = $r.Value }
$roleName = @{}; foreach ($d in Get-MgRoleManagementDirectoryRoleDefinition -All) { $roleName[$d.Id] = $d.DisplayName }
$spName = @{}
function Get-SpName($id) {
  if (-not $spName.ContainsKey($id)) {
    try { $spName[$id] = (Get-MgServicePrincipal -ServicePrincipalId $id -Property displayName -ErrorAction Stop).DisplayName } catch { $spName[$id] = $id }
  }
  Get-Shown $spName[$id]
}

"Before: $Before"
"After:  $After"

"`n=== 1. Apps added or removed ==="
$appsOld = Read-Snap $Before 'applications.json'; $appsNew = Read-Snap $After 'applications.json'
$c = Compare-ById $appsOld $appsNew
foreach ($a in $c.Added)   { Say "added: $(Get-Shown $a.DisplayName)" }
foreach ($a in $c.Removed) { Say "removed: $(Get-Shown $a.DisplayName)" }

"`n=== 2. App credentials added or removed ==="
$pairs = @($c.Both) + @($c.Added | ForEach-Object { [pscustomobject]@{ Old = $null; New = $_ } })
foreach ($p in $pairs) {
  $name = Get-Shown $p.New.DisplayName
  foreach ($kind in 'PasswordCredentials', 'KeyCredentials') {
    $label = if ($kind -eq 'PasswordCredentials') { 'client secret' } else { 'certificate' }
    $oldIds = @(if ($p.Old) { $p.Old.$kind | Where-Object { $_ } | ForEach-Object { $_.KeyId } })
    $newIds = @($p.New.$kind | Where-Object { $_ } | ForEach-Object { $_.KeyId })
    foreach ($k in @($p.New.$kind | Where-Object { $_ -and $_.KeyId -notin $oldIds })) { Say "${name}: $label added, ends $(Get-Day $k.EndDateTime)" }
    if ($p.Old) { foreach ($k in @($p.Old.$kind | Where-Object { $_ -and $_.KeyId -notin $newIds })) { Say "${name}: $label removed" } }
  }
}

"`n=== 3. Microsoft Graph application permissions added or removed ==="
$c = Compare-ById (Read-Snap $Before 'graph-app-permissions.json') (Read-Snap $After 'graph-app-permissions.json')
foreach ($x in $c.Added)   { Say "added: $(Get-Shown $x.PrincipalDisplayName) -> $($permName[$x.AppRoleId.ToString()])" }
foreach ($x in $c.Removed) { Say "removed: $(Get-Shown $x.PrincipalDisplayName) -> $($permName[$x.AppRoleId.ToString()])" }

"`n=== 4. Delegated permission grants added, removed or changed ==="
$c = Compare-ById (Read-Snap $Before 'delegated-grants.json') (Read-Snap $After 'delegated-grants.json')
$who = { param($g) if ($g.ConsentType -eq 'AllPrincipals') { 'for every user' } else { 'for one user' } }
foreach ($g in $c.Added)   { Say "added: $(Get-SpName $g.ClientId) -> $("$($g.Scope)".Trim()) ($(& $who $g))" }
foreach ($g in $c.Removed) { Say "removed: $(Get-SpName $g.ClientId) -> $("$($g.Scope)".Trim()) ($(& $who $g))" }
foreach ($b in $c.Both)    { if ("$($b.Old.Scope)".Trim() -ne "$($b.New.Scope)".Trim()) { Say "changed: $(Get-SpName $b.New.ClientId) -> now $("$($b.New.Scope)".Trim()) ($(& $who $b.New))" } }

"`n=== 5. Directory role assignments added or removed ==="
$c = Compare-ById (Read-Snap $Before 'role-assignments.json') (Read-Snap $After 'role-assignments.json')
foreach ($x in $c.Added)   { Say "added: $(Get-Shown $x.Principal.AdditionalProperties.displayName) -> $($roleName[$x.RoleDefinitionId])" }
foreach ($x in $c.Removed) { Say "removed: $(Get-Shown $x.Principal.AdditionalProperties.displayName) -> $($roleName[$x.RoleDefinitionId])" }

"`n=== 6. Conditional Access policies added, removed or changed ==="
$c = Compare-ById (Read-Snap $Before 'ca-policies.json') (Read-Snap $After 'ca-policies.json')
foreach ($x in $c.Added)   { Say "added: $($x.DisplayName) ($($x.State))" }
foreach ($x in $c.Removed) { Say "removed: $($x.DisplayName)" }
foreach ($b in $c.Both)    { if ("$($b.Old.State)" -ne "$($b.New.State)" -or "$($b.Old.ModifiedDateTime)" -ne "$($b.New.ModifiedDateTime)") { Say "changed: $($b.New.DisplayName) (state now $($b.New.State))" } }

"`n=== 7. Summary ==="
"Differences found: $total"
"The snapshots show what changed. They don't show who changed it or when, and a role switched on and off between two snapshots doesn't appear at all."
Disconnect-MgGraph | Out-Null
