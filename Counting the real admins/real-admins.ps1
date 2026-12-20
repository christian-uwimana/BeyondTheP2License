# real-admins.ps1
# Question: how many identities can really become Global Administrator?
# Read-only: this script only reads from the tenant. It never changes anything.

. "$HOME\tenant-data\config.ps1"
Connect-MgGraph -TenantId $tenantId -ClientId $appId -CertificateThumbprint $thumb -NoWelcome

# Looks up the name and type behind an ID (and remembers it, so each ID is looked up once)
$cache = @{}
function Get-Obj($id) {
  if (-not $cache.ContainsKey($id)) {
    try {
      $o = Get-MgDirectoryObject -DirectoryObjectId $id -ErrorAction Stop
      $cache[$id] = [pscustomobject]@{ Name = $o.AdditionalProperties.displayName; Type = ($o.AdditionalProperties.'@odata.type' -replace '#microsoft.graph.','') }
    } catch { $cache[$id] = [pscustomobject]@{ Name = "(not found: $id)"; Type = 'unknown' } }
  }
  $cache[$id]
}
# Everyone who can reach Global Administrator by any route, each counted once
$everyone = [System.Collections.Generic.HashSet[string]]::new()
$ga = Get-MgRoleManagementDirectoryRoleDefinition -Filter "displayName eq 'Global Administrator'"

"`n=== 1. Who holds Global Administrator right now ==="
$active = @(Get-MgRoleManagementDirectoryRoleAssignmentScheduleInstance -All -Filter "roleDefinitionId eq '$($ga.Id)'")
$active | ForEach-Object {
  [pscustomobject]@{
    Who  = (Get-Obj $_.PrincipalId).Name
    Type = (Get-Obj $_.PrincipalId).Type
    How  = $(if ($_.AssignmentType -eq 'Activated') { 'switched on through PIM' } elseif ($_.EndDateTime) { "until $($_.EndDateTime)" } else { 'permanent' })
  }
} | Format-Table -AutoSize

"`n=== 2. Who is eligible to switch it on through PIM ==="
$eligible = @(Get-MgRoleManagementDirectoryRoleEligibilitySchedule -All -Filter "roleDefinitionId eq '$($ga.Id)'")
if (-not $eligible) { "Nobody." } else {
  $eligible | ForEach-Object { [pscustomobject]@{ Who = (Get-Obj $_.PrincipalId).Name; Type = (Get-Obj $_.PrincipalId).Type } } | Format-Table -AutoSize
}

"`n=== 3. Members of any group that holds it ==="
$gaHolders = @($active | ForEach-Object PrincipalId) + @($eligible | ForEach-Object PrincipalId) | Select-Object -Unique
$groups = @($gaHolders | Where-Object { (Get-Obj $_).Type -eq 'group' })
if (-not $groups) { "No group holds Global Administrator." }
foreach ($g in $groups) {
  "Group: $((Get-Obj $g).Name)"
  Get-MgGroupMember -GroupId $g -All | ForEach-Object { "  - $($_.AdditionalProperties.displayName)"; [void]$everyone.Add($_.Id) }
}
$gaHolders | Where-Object { (Get-Obj $_).Type -ne 'group' } | ForEach-Object { [void]$everyone.Add($_) }

"`n=== 4. How each Global Administrator can sign in ==="
$gaUsers = @($everyone | Where-Object { (Get-Obj $_).Type -eq 'user' })
Get-MgReportAuthenticationMethodUserRegistrationDetail -All | Where-Object { $_.Id -in $gaUsers } |
  Select-Object UserPrincipalName, IsMfaRegistered, @{n='Methods';e={$_.MethodsRegistered -join ', '}} | Format-Table -AutoSize

"`n=== 5. Conditional Access: is each policy on, and who does it leave out? ==="
Get-MgIdentityConditionalAccessPolicy -All | ForEach-Object {
  [pscustomobject]@{
    Policy          = $_.DisplayName
    State           = $_.State
    LeavesOutUsers  = (@($_.Conditions.Users.ExcludeUsers)  | Where-Object { $_ } | ForEach-Object { if ($_ -match '^[0-9a-fA-F-]{36}$') { (Get-Obj $_).Name } else { $_ } }) -join ', '
    LeavesOutGroups = (@($_.Conditions.Users.ExcludeGroups) | Where-Object { $_ } | ForEach-Object { (Get-Obj $_).Name }) -join ', '
  }
} | Format-Table -AutoSize -Wrap

"`n=== 6. Roles that can create or take over a Global Administrator ==="
$rows = foreach ($r in 'Privileged Role Administrator','Privileged Authentication Administrator','Application Administrator','Cloud Application Administrator') {
  $def = Get-MgRoleManagementDirectoryRoleDefinition -Filter "displayName eq '$r'"
  foreach ($a in Get-MgRoleManagementDirectoryRoleAssignmentScheduleInstance -All -Filter "roleDefinitionId eq '$($def.Id)'") {
    [pscustomobject]@{ Role = $r; How = 'active'; Who = (Get-Obj $a.PrincipalId).Name; Type = (Get-Obj $a.PrincipalId).Type; Id = $a.PrincipalId } }
  foreach ($e in Get-MgRoleManagementDirectoryRoleEligibilitySchedule -All -Filter "roleDefinitionId eq '$($def.Id)'") {
    [pscustomobject]@{ Role = $r; How = 'eligible'; Who = (Get-Obj $e.PrincipalId).Name; Type = (Get-Obj $e.PrincipalId).Type; Id = $e.PrincipalId } }
}
if ($rows) { $rows | Select-Object Role, How, Who, Type | Format-Table -AutoSize; $rows | ForEach-Object { [void]$everyone.Add($_.Id) } } else { "Nobody holds these roles." }

"`n=== 7. Apps that can make themselves Global Administrator ==="
$graph = Get-MgServicePrincipal -Filter "appId eq '00000003-0000-0000-c000-000000000000'"
$perm = @{}; $graph.AppRoles | ForEach-Object { $perm[$_.Id.ToString()] = $_.Value }
$dangerApps = @(Get-MgServicePrincipalAppRoleAssignedTo -ServicePrincipalId $graph.Id -All |
  Where-Object { $perm[$_.AppRoleId.ToString()] -in 'RoleManagement.ReadWrite.Directory','AppRoleAssignment.ReadWrite.All' })
if ($dangerApps) { $dangerApps | Select-Object @{n='App';e={$_.PrincipalDisplayName}}, @{n='Permission';e={$perm[$_.AppRoleId.ToString()]}} | Format-Table -AutoSize } else { "None." }

"`n=== 8. Who owns those apps (an owner can act as the app) ==="
foreach ($d in ($dangerApps | Sort-Object PrincipalId -Unique)) {
  [void]$everyone.Add($d.PrincipalId)
  $sp  = Get-MgServicePrincipal -ServicePrincipalId $d.PrincipalId
  $app = Get-MgApplication -Filter "appId eq '$($sp.AppId)'"
  if (-not $app) { "$($sp.DisplayName): registered outside this tenant, owners not visible here"; continue }
  $owners = @(Get-MgApplicationOwner -ApplicationId $app.Id -All)
  $owners | ForEach-Object { [void]$everyone.Add($_.Id) }
  "{0}: {1}" -f $sp.DisplayName, $(if ($owners) { ($owners | ForEach-Object { $_.AdditionalProperties.displayName }) -join ', ' } else { 'no owners' })
}

"`n=== 9. Summary ==="
$holdNow = @($active | ForEach-Object PrincipalId | Select-Object -Unique)
"Hold Global Administrator right now: $($holdNow.Count) (people: $(@($holdNow | Where-Object { (Get-Obj $_).Type -eq 'user' }).Count), apps: $(@($holdNow | Where-Object { (Get-Obj $_).Type -eq 'servicePrincipal' }).Count))"
"Can become Global Administrator by any route above, each counted once: $($everyone.Count)"
Disconnect-MgGraph | Out-Null