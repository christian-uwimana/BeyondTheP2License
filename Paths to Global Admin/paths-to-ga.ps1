# paths-to-ga.ps1
# Question: which chains of ordinary links lead an account or an app to Global Administrator?
# Read-only: this script only reads from the tenant. It shows that each link exists and never uses one.

. "$HOME\tenant-data\config.ps1"
Connect-MgGraph -TenantId $tenantId -ClientId $appId -CertificateThumbprint $thumb -NoWelcome
$maxSteps = 4

# Names shown in the output: lab accounts, lab apps and groups, the managed environment's apps, and Microsoft's own apps.
# Anything else is shown as "Other user N", "Other group N" or "Other app N" so names from other work stay private.
$showUsers  = 'System Administrator','Chris (Standing Admin)','Chris (Just-in-Time Admin)','Chris (App Operations)',
              'Service Desk Analyst','Finance Analyst','Operations Coordinator','Emergency Access 01','Emergency Access 02',
              'Uwimana Christian (Admin)','NotForUseBreakGlass','emergency1'
$showApps   = 'graph-reader','fin-sync','hr-sync','mail-archive','team-calendar','ProvisioningHealthPME',
              'managedenvironments-ar-tenant-connector-ame','MCAPSGov-AutomationApp','MCAPSGovernance-AutomationApp'
$showGroups = 'IT Platform Team'
$microsoftApps = 'f8cdef31-a31e-4b4a-93e4-5f571e91255a'   # the tenant that owns Microsoft's first-party apps

# ---- Every user, group, app and role is a node; every relationship is a link ----
$nodes = @{}
$edges = [System.Collections.Generic.List[object]]::new()
function Add-Edge($from, $to, $how) { $edges.Add([pscustomobject]@{ From = $from; To = $to; How = $how }) }
function Resolve-Node($id) {
  if ($nodes.ContainsKey($id)) { return }
  try {
    $o = Get-MgDirectoryObject -DirectoryObjectId $id -ErrorAction Stop
    $type = $o.AdditionalProperties.'@odata.type' -replace '#microsoft.graph.', ''
    $name = $o.AdditionalProperties.displayName
    $shown = switch ($type) {
      'user'             { $name -in $showUsers }
      'group'            { $name -in $showGroups }
      'servicePrincipal' { $name -in $showApps -or "$($o.AdditionalProperties.appOwnerOrganizationId)" -eq $microsoftApps }
      default            { $false }
    }
  } catch { $type = 'unknown'; $name = $id; $shown = $false }
  $nodes[$id] = [pscustomobject]@{ Type = $type; Name = $name; Shown = $shown; Label = $null }
}
$counter = @{}
function Get-Label($id) {
  $n = $nodes[$id]
  if ($n.Shown) { return $n.Name }
  if (-not $n.Label) {
    $kind = switch ($n.Type) { 'user' { 'user' } 'group' { 'group' } 'servicePrincipal' { 'app' } default { 'object' } }
    $counter[$kind] = 1 + [int]$counter[$kind]
    $n.Label = "Other $kind $($counter[$kind]) (name withheld)"
  }
  $n.Label
}

"`n=== 1. Links the script follows ==="
@'
- holds, or is eligible through PIM for, one of these roles (tenant-wide only):
  Global Administrator, Privileged Role Administrator, Privileged Authentication Administrator,
  Application Administrator, Cloud Application Administrator
- Privileged Role Administrator            -> can assign Global Administrator to anyone
- Privileged Authentication Administrator  -> can reset the password and sign-in methods of any Global Administrator
- Application or Cloud Application Admin   -> can add credentials to any app registration, then act as that app
- owns an app registration                 -> can add credentials to it, then act as that app
- app has RoleManagement.ReadWrite.Directory -> can assign Global Administrator
- app has AppRoleAssignment.ReadWrite.All  -> can grant itself RoleManagement.ReadWrite.Directory
- app has Application.ReadWrite.All        -> can add credentials to any other app registration
- is a member of, or owns, a group that holds one of the roles above
'@

# ---- Roles ----
$GA = 'role:Global Administrator'
$roleLinks = [ordered]@{
  'Global Administrator'                    = $null
  'Privileged Role Administrator'           = 'can assign Global Administrator to anyone'
  'Privileged Authentication Administrator' = 'can reset the password and sign-in methods of any'
  'Application Administrator'               = 'can add credentials to any app registration, including'
  'Cloud Application Administrator'         = 'can add credentials to any app registration, including'
}
$roleHolders = [ordered]@{}
foreach ($roleName in $roleLinks.Keys) {
  $rid = "role:$roleName"
  $nodes[$rid] = [pscustomobject]@{ Type = 'role'; Name = $roleName; Shown = $true; Label = $null }
  $def = Get-MgRoleManagementDirectoryRoleDefinition -Filter "displayName eq '$roleName'"
  $count = 0
  foreach ($a in Get-MgRoleManagementDirectoryRoleAssignment -All -Filter "roleDefinitionId eq '$($def.Id)'") {
    if ($a.DirectoryScopeId -ne '/') { continue }
    Resolve-Node $a.PrincipalId; Add-Edge $a.PrincipalId $rid 'holds'; $count++
  }
  foreach ($e in Get-MgRoleManagementDirectoryRoleEligibilitySchedule -All -Filter "roleDefinitionId eq '$($def.Id)'") {
    if ($e.DirectoryScopeId -ne '/') { continue }
    Resolve-Node $e.PrincipalId; Add-Edge $e.PrincipalId $rid 'is eligible through PIM for'; $count++
  }
  $roleHolders[$roleName] = $count
}
Add-Edge 'role:Privileged Role Administrator' $GA $roleLinks['Privileged Role Administrator']
Add-Edge 'role:Privileged Authentication Administrator' $GA $roleLinks['Privileged Authentication Administrator']

# ---- Apps: owners, and the two app admin roles ----
$spByAppId = @{}
foreach ($sp in Get-MgServicePrincipal -All -Property id,appId,displayName,appOwnerOrganizationId) {
  $spByAppId[$sp.AppId] = $sp.Id
  if (-not $nodes.ContainsKey($sp.Id)) {
    $nodes[$sp.Id] = [pscustomobject]@{ Type = 'servicePrincipal'; Name = $sp.DisplayName
      Shown = ($sp.DisplayName -in $showApps -or "$($sp.AppOwnerOrganizationId)" -eq $microsoftApps); Label = $null }
  }
}
$apps = @(Get-MgApplication -All -Property id,appId,displayName)
$appSpIds = @()
$ownerLinks = 0
foreach ($app in $apps) {
  $spId = $spByAppId[$app.AppId]
  if (-not $spId) { continue }
  $appSpIds += $spId
  foreach ($o in Get-MgApplicationOwner -ApplicationId $app.Id -All) {
    Resolve-Node $o.Id; Add-Edge $o.Id $spId 'owns, so can add credentials to'; $ownerLinks++
  }
}
foreach ($r in 'Application Administrator', 'Cloud Application Administrator') {
  foreach ($spId in $appSpIds) { Add-Edge "role:$r" $spId $roleLinks[$r] }
}

# ---- Microsoft Graph application permissions that lead on ----
$graph = Get-MgServicePrincipal -Filter "appId eq '00000003-0000-0000-c000-000000000000'"
$permName = @{}; foreach ($r in $graph.AppRoles) { $permName[$r.Id.ToString()] = $r.Value }
$permLinks = 0
foreach ($x in Get-MgServicePrincipalAppRoleAssignedTo -ServicePrincipalId $graph.Id -All) {
  if ($x.PrincipalType -ne 'ServicePrincipal') { continue }
  switch ($permName[$x.AppRoleId.ToString()]) {
    'RoleManagement.ReadWrite.Directory' { Add-Edge $x.PrincipalId $GA 'has RoleManagement.ReadWrite.Directory, so can assign'; $permLinks++ }
    'AppRoleAssignment.ReadWrite.All'    { Add-Edge $x.PrincipalId $GA 'has AppRoleAssignment.ReadWrite.All, so can grant itself RoleManagement.ReadWrite.Directory and assign'; $permLinks++ }
    'Application.ReadWrite.All'          { foreach ($spId in $appSpIds) { if ($spId -ne $x.PrincipalId) { Add-Edge $x.PrincipalId $spId 'has Application.ReadWrite.All, so can add credentials to' } }; $permLinks++ }
  }
}

# ---- Groups that hold one of the roles: their members and owners ----
$roleGroups = @($edges | Where-Object { $_.To -like 'role:*' -and $nodes[$_.From].Type -eq 'group' } | ForEach-Object From | Select-Object -Unique)
foreach ($g in $roleGroups) {
  foreach ($m in Get-MgGroupMember -GroupId $g -All) { Resolve-Node $m.Id; Add-Edge $m.Id $g 'is a member of' }
  foreach ($o in Get-MgGroupOwner -GroupId $g -All)  { Resolve-Node $o.Id; Add-Edge $o.Id $g 'owns, so can add members to' }
}

# ---- Find the shortest chain from each identity to Global Administrator ----
$next = @{}
foreach ($e in $edges) {
  if (-not $next.ContainsKey($e.From)) { $next[$e.From] = [System.Collections.Generic.List[object]]::new() }
  $next[$e.From].Add($e)
}
function Find-Path($start) {
  $prev  = @{ $start = $null }
  $queue = [System.Collections.Generic.Queue[object]]::new()
  $queue.Enqueue([pscustomobject]@{ Id = $start; Depth = 0 })
  while ($queue.Count -gt 0 -and -not $prev.ContainsKey($GA)) {
    $item = $queue.Dequeue()
    if ($item.Depth -ge $maxSteps -or -not $next.ContainsKey($item.Id)) { continue }
    foreach ($e in $next[$item.Id]) {
      if ($prev.ContainsKey($e.To)) { continue }
      $prev[$e.To] = $e
      $queue.Enqueue([pscustomobject]@{ Id = $e.To; Depth = $item.Depth + 1 })
    }
  }
  if (-not $prev.ContainsKey($GA)) { return $null }
  $path = @(); $n = $GA
  while ($prev[$n]) { $path = @($prev[$n]) + $path; $n = $prev[$n].From }
  return ,$path
}
$holdGa = @($edges | Where-Object { $_.To -eq $GA -and $_.How -eq 'holds' } | ForEach-Object From | Select-Object -Unique)
$found = foreach ($id in @($nodes.Keys)) {
  $n = $nodes[$id]
  if ($n.Type -notin 'user', 'servicePrincipal' -or $id -in $holdGa) { continue }
  $p = Find-Path $id
  if ($p) { [pscustomobject]@{ Id = $id; Type = $n.Type; Steps = $p.Count; Path = $p } }
}
$found = @($found)
function Show-Path($f) {
  "`n{0}  ({1} {2})" -f (Get-Label $f.Id), $f.Steps, $(if ($f.Steps -eq 1) { 'step' } else { 'steps' })
  foreach ($e in $f.Path) { "    {0}  --{1}-->  {2}" -f (Get-Label $e.From), $e.How, (Get-Label $e.To) }
}

"`n=== 2. What was read ==="
foreach ($k in $roleHolders.Keys) { "{0,-58} {1}" -f "Holders of $k (active or eligible, tenant-wide):", $roleHolders[$k] }
"{0,-58} {1}" -f 'Groups that hold one of these roles:', $roleGroups.Count
"{0,-58} {1}" -f 'App registrations in this tenant:', $apps.Count
"{0,-58} {1}" -f 'Owner links to app registrations:', $ownerLinks
"{0,-58} {1}" -f 'Graph permissions that lead on (see section 1):', $permLinks
"{0,-58} {1}" -f 'Links in total:', $edges.Count

"`n=== 3. People who can reach Global Administrator without holding it ==="
$people = @($found | Where-Object Type -eq 'user' | Sort-Object Steps, @{ e = { -not $nodes[$_.Id].Shown } }, @{ e = { $nodes[$_.Id].Name } })
if ($people) { foreach ($f in $people) { Show-Path $f } } else { 'None.' }

"`n=== 4. Apps that can reach Global Administrator without holding it ==="
$appsFound = @($found | Where-Object Type -eq 'servicePrincipal' | Sort-Object Steps, @{ e = { -not $nodes[$_.Id].Shown } }, @{ e = { $nodes[$_.Id].Name } })
if ($appsFound) { foreach ($f in $appsFound) { Show-Path $f } } else { 'None.' }

"`n=== 5. Checked, and no path found within $maxSteps steps ==="
$withPath = @($found | ForEach-Object Id)
$labNames = $showUsers + $showApps
$noPath = @($nodes.Keys | Where-Object { $nodes[$_].Name -in $labNames -and $nodes[$_].Type -in 'user', 'servicePrincipal' -and $_ -notin $withPath -and $_ -notin $holdGa })
"Lab accounts and apps with no path: $(if ($noPath) { ($noPath | ForEach-Object { $nodes[$_].Name } | Sort-Object) -join ', ' } else { 'none' })"
$otherLinked = @($nodes.Keys | Where-Object { $next.ContainsKey($_) -and -not $nodes[$_].Shown -and $nodes[$_].Type -in 'user', 'servicePrincipal' -and $_ -notin $withPath -and $_ -notin $holdGa })
"Other identities with links but no path: $($otherLinked.Count)"

"`n=== 6. Summary ==="
"Hold Global Administrator right now: $($holdGa.Count)"
"Can reach it without holding it, each counted once: $($people.Count) people and $($appsFound.Count) apps"
if ($found) {
  $steps = $found | Measure-Object Steps -Minimum -Maximum
  "Shortest path: $($steps.Minimum) step(s). Longest shortest path: $($steps.Maximum) steps (search limit $maxSteps)."
}
Disconnect-MgGraph | Out-Null
