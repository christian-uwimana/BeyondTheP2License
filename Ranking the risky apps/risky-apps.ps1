# risky-apps.ps1
# Question: which apps in this tenant are the most dangerous, and why?
# Read-only: this script only reads from the tenant. It never changes anything.
# Every app is scored with the same written rules (section 1), so anyone can check the result by hand.

. "$HOME\tenant-data\config.ps1"
Connect-MgGraph -TenantId $tenantId -ClientId $appId -CertificateThumbprint $thumb -NoWelcome
$now = (Get-Date).ToUniversalTime()

# Names shown in the output: the lab apps, the managed environment's apps, and Microsoft's own apps.
# Any other app is shown as "Other app N (name withheld)". Its real name goes only to the private CSV.
$showNames = 'graph-reader','fin-sync','hr-sync','mail-archive','team-calendar',
             'ProvisioningHealthPME','managedenvironments-ar-tenant-connector-ame',
             'MCAPSGov-AutomationApp','MCAPSGovernance-AutomationApp'
$microsoftApps = 'f8cdef31-a31e-4b4a-93e4-5f571e91255a'   # the tenant that owns Microsoft's first-party apps
function Test-Shown($sp) { $sp.DisplayName -in $showNames -or "$($sp.AppOwnerOrganizationId)" -eq $microsoftApps }
# Shortens a long list to its first five items
function Get-Short($list) {
  $l = @($list)
  if ($l.Count -le 5) { $l -join ', ' } else { ($l[0..4] -join ', ') + " and $($l.Count - 5) more" }
}

"`n=== 1. Scoring rules ==="
@'
+5  Holds Global Administrator, or a Microsoft Graph permission that lets it grant itself
    Global Administrator (RoleManagement.ReadWrite.Directory, AppRoleAssignment.ReadWrite.All)
+3  Otherwise, holds another high-impact Microsoft Graph application permission
    (any *.ReadWrite.All, Mail.Read, Mail.ReadWrite, Mail.Send, Files.Read.All,
    Sites.Read.All, Sites.FullControl.All)
+2  Has delegated permissions granted for every user that can write, send mail,
    or read mail or files (ReadWrite, AccessAsUser, Mail.*, Files.*, Sites.*)
+2  Is owned by a user who holds no admin role, or by a guest
+1  Has a client secret (a password) rather than only certificates
+1  Has a credential that lasts more than one year (366 days)
+1  Is registered in this tenant and has no owner
+1  Holds a permission but has no sign-in in the last 30 days
'@

# ---- Read everything once ----
# Everyone who holds an admin role, active or eligible (used to judge app owners)
$roleHolders = [System.Collections.Generic.HashSet[string]]::new()
foreach ($a in Get-MgRoleManagementDirectoryRoleAssignment -All) { [void]$roleHolders.Add($a.PrincipalId) }
foreach ($e in Get-MgRoleManagementDirectoryRoleEligibilitySchedule -All) { [void]$roleHolders.Add($e.PrincipalId) }

# Who holds Global Administrator
$ga = Get-MgRoleManagementDirectoryRoleDefinition -Filter "displayName eq 'Global Administrator'"
$gaHolders = @(Get-MgRoleManagementDirectoryRoleAssignment -All -Filter "roleDefinitionId eq '$($ga.Id)'" | ForEach-Object PrincipalId)

# Microsoft Graph application permissions, per app
$graph = Get-MgServicePrincipal -Filter "appId eq '00000003-0000-0000-c000-000000000000'"
$permName = @{}; foreach ($r in $graph.AppRoles) { $permName[$r.Id.ToString()] = $r.Value }
$appPerms = @{}
foreach ($x in Get-MgServicePrincipalAppRoleAssignedTo -ServicePrincipalId $graph.Id -All) {
  if ($x.PrincipalType -ne 'ServicePrincipal') { continue }
  if (-not $appPerms.ContainsKey($x.PrincipalId)) { $appPerms[$x.PrincipalId] = @() }
  $appPerms[$x.PrincipalId] += $permName[$x.AppRoleId.ToString()]
}

# Delegated permissions granted for every user (consent type AllPrincipals), per app
$allUserGrants = @{}
foreach ($g in Get-MgOauth2PermissionGrant -All) {
  if ($g.ConsentType -ne 'AllPrincipals') { continue }
  $scopes = @($g.Scope -split ' ' | Where-Object { $_ })
  if ($allUserGrants.ContainsKey($g.ClientId)) { $allUserGrants[$g.ClientId] += $scopes } else { $allUserGrants[$g.ClientId] = $scopes }
}

# Last sign-in of every app (beta report). If it can't be read, the sign-in rule is skipped.
$lastSignIn = @{}; $signInKnown = $true
try {
  $uri = 'https://graph.microsoft.com/beta/reports/servicePrincipalSignInActivities'
  while ($uri) {
    $page = Invoke-MgGraphRequest -Method GET -Uri $uri -ErrorAction Stop
    foreach ($s in $page.value) {
      $t = $s.lastSignInActivity.lastSignInDateTime
      if ($t) { $lastSignIn[$s.appId] = ([datetime]$t).ToUniversalTime() }
    }
    $uri = $page.'@odata.nextLink'
  }
} catch { $signInKnown = $false; $signInError = $_.Exception.Message }

# The report can lag behind, so before giving the "no sign-in" point, check the sign-in logs too
$since = $now.AddDays(-30).ToString('yyyy-MM-ddTHH:mm:ssZ')
$logChecks = 0; $logFound = 0; $logError = $null
function Get-LoggedSignIn($appId) {
  foreach ($type in 'servicePrincipal','interactiveUser','nonInteractiveUser') {
    $f = "appId eq '$appId' and createdDateTime ge $since and signInEventTypes/any(t: t eq '$type')"
    $r = Invoke-MgGraphRequest -Method GET -Uri ("https://graph.microsoft.com/beta/auditLogs/signIns?`$top=1&`$filter=" + [uri]::EscapeDataString($f)) -ErrorAction Stop
    if (@($r.value).Count -gt 0) { return ([datetime]$r.value[0].createdDateTime).ToUniversalTime() }
  }
  $null
}

# App registrations in this tenant (they hold the credentials and owners), and all service principals
$apps = @{}
foreach ($a in Get-MgApplication -All -Property id,appId,displayName,passwordCredentials,keyCredentials) { $apps[$a.AppId] = $a }
$sps = @(Get-MgServicePrincipal -All -Property id,appId,displayName,appOwnerOrganizationId,servicePrincipalType)

# ---- Score each app ----
$rows = foreach ($sp in $sps) {
  $perms  = if ($appPerms.ContainsKey($sp.Id)) { @($appPerms[$sp.Id] | Where-Object { $_ } | Select-Object -Unique) } else { @() }
  $isGa   = $sp.Id -in $gaHolders
  $deleg  = $allUserGrants.ContainsKey($sp.Id)
  $app    = $apps[$sp.AppId]
  $access = $isGa -or $perms.Count -gt 0 -or $deleg
  if (-not $access -and -not $app) { continue }   # nothing to score

  $shown = Test-Shown $sp
  $score = 0
  $why   = [System.Collections.Generic.List[string]]::new()

  # What the app can do
  $toGa = @($perms | Where-Object { $_ -in 'RoleManagement.ReadWrite.Directory','AppRoleAssignment.ReadWrite.All' })
  $high = @($perms | Where-Object { $_ -like '*.ReadWrite.All' -or $_ -in 'Mail.Read','Mail.ReadWrite','Mail.Send','Files.Read.All','Sites.Read.All','Sites.FullControl.All' })
  if ($isGa -or $toGa) {
    $what = @(); if ($isGa) { $what += 'holds Global Administrator' }; if ($toGa) { $what += ($toGa -join ', ') }
    $score += 5; $why.Add("+5 holds or can grant itself Global Administrator ($($what -join '; '))")
  } elseif ($high) {
    $score += 3; $why.Add("+3 high-impact Graph permission ($(Get-Short $high))")
  }
  $other = @($perms | Where-Object { $_ -notin $toGa -and $_ -notin $high })
  if ($other) { $why.Add("   other Graph application permissions, no points ($(Get-Short $other))") }

  if ($deleg) {
    $risky = @($allUserGrants[$sp.Id] | Where-Object { $_ -match 'ReadWrite|AccessAsUser|^Mail\.|^Files\.|^Sites\.' } | Select-Object -Unique)
    if ($risky) { $score += 2; $why.Add("+2 delegated permissions granted for every user ($(Get-Short $risky))") }
  }

  # How easy it is to become the app: owners and credentials (visible only for apps registered here)
  if ($app) {
    $owners = @(Get-MgApplicationOwner -ApplicationId $app.Id -All)
    if (-not $owners) { $score += 1; $why.Add('+1 no owner') }
    else {
      $guests = 0; $plain = @()
      foreach ($o in $owners) {
        if ($o.AdditionalProperties.'@odata.type' -ne '#microsoft.graph.user') { continue }
        $u = Get-MgUser -UserId $o.Id -Property id,displayName,userType
        if ($u.UserType -eq 'Guest') { $guests++ }
        elseif (-not $roleHolders.Contains($u.Id)) { $plain += $u.DisplayName }
      }
      if ($guests -or $plain) {
        $who = @()
        if ($guests) { $who += $(if ($guests -eq 1) { 'a guest account' } else { "$guests guest accounts" }) }
        if ($plain)  { $who += $(if ($shown) { $plain -join ', ' } elseif ($plain.Count -eq 1) { '1 member with no admin role' } else { "$($plain.Count) members with no admin role" }) }
        $score += 2; $why.Add("+2 owned by someone with no admin role ($($who -join ' and '))")
      }
    }
    $live = @()
    foreach ($c in $app.PasswordCredentials) { if ($c.EndDateTime -gt $now) { $live += [pscustomobject]@{ Type = 'secret'; Days = [int]($c.EndDateTime - $c.StartDateTime).TotalDays } } }
    foreach ($c in $app.KeyCredentials)      { if ($c.EndDateTime -gt $now) { $live += [pscustomobject]@{ Type = 'certificate'; Days = [int]($c.EndDateTime - $c.StartDateTime).TotalDays } } }
    if ($live | Where-Object Type -eq 'secret') { $score += 1; $why.Add('+1 has a client secret') }
    $long = @($live | Where-Object Days -gt 366)
    if ($long) { $score += 1; $why.Add("+1 credential lasts more than a year ($(($long | ForEach-Object { "$($_.Type), $($_.Days) days" }) -join '; '))") }
    if (-not $live) { $why.Add('   no active credential') }
  } elseif ($access) {
    $why.Add('   registered outside this tenant: owners and credentials not visible here')
  }

  # Is anyone using it?
  if ($access -and $signInKnown) {
    $last = $lastSignIn[$sp.AppId]
    if ((-not $last -or $last -lt $now.AddDays(-30)) -and -not $logError) {
      $script:logChecks++
      try { $logged = Get-LoggedSignIn $sp.AppId; if ($logged) { $last = $logged; $script:logFound++ } }
      catch { $script:logError = $_.Exception.Message }
    }
    if (-not $last -or $last -lt $now.AddDays(-30)) {
      $score += 1; $why.Add("+1 no sign-in in the last 30 days (last: $(if ($last) { $last.ToString('yyyy-MM-dd') } else { 'none recorded' }))")
    }
  }

  [pscustomobject]@{ App = $null; RealName = $sp.DisplayName; Shown = $shown; Score = $score; Why = $why }
}
# Rank, then number the withheld apps in rank order (Other app 1 is the highest-scoring one)
$sorted = @($rows | Sort-Object @{ e = 'Score'; Descending = $true }, @{ e = { [int](-not $_.Shown) } }, RealName)
$hidden = 0
foreach ($r in $sorted) { if ($r.Shown) { $r.App = $r.RealName } else { $hidden++; $r.App = "Other app $hidden (name withheld)" } }
$ranked = @($sorted | Where-Object Score -gt 0)

"`n=== 2. What was read ==="
"App registrations in this tenant:                          $($apps.Count)"
"Apps with a Microsoft Graph application permission:        $($appPerms.Count)"
"Apps with delegated permissions granted for every user:    $($allUserGrants.Count)"
"Apps that hold Global Administrator:                       $(@($sps | Where-Object { $_.Id -in $gaHolders }).Count)"
if ($signInKnown) { "App sign-in activity report:                               read" }
else { "App sign-in activity report:                               NOT read, so the sign-in rule was skipped ($signInError)" }
if ($logError) { "Sign-in logs:                                              could not be checked ($logError)" }
elseif ($signInKnown) { "Apps with no recent sign-in in the report, checked in logs: $logChecks (sign-ins found in logs: $logFound)" }

"`n=== 3. Apps ranked by score (highest first) ==="
$i = 0
foreach ($r in $ranked) {
  $i++
  "`n#{0}  {1}  (score {2})" -f $i, $r.App, $r.Score
  foreach ($w in $r.Why) { "    $w" }
}

"`n=== 4. Who can consent to apps ==="
try {
  $authz = Invoke-MgGraphRequest -Method GET -Uri 'https://graph.microsoft.com/v1.0/policies/authorizationPolicy' -ErrorAction Stop
  $self  = @($authz.defaultUserRolePermissions.permissionGrantPoliciesAssigned | Where-Object { $_ -like 'ManagePermissionGrantsForSelf.*' })
  $meaning = switch -Wildcard ($self -join ',') {
    ''                                     { 'Users cannot consent to apps.'; break }
    '*microsoft-user-default-recommended*' { "Let Microsoft manage consent settings (Microsoft's recommended setting)."; break }
    '*microsoft-user-default-low*'         { 'Users can consent to apps from verified publishers, for selected permissions.'; break }
    '*microsoft-user-default-legacy*'      { 'Users can consent to any app, for permissions that do not need an admin.'; break }
    default                                { 'A custom consent policy is assigned.' }
  }
  "User consent: $meaning"
  "Policies assigned: $(if ($self) { $self -join ', ' } else { 'none' })"
} catch { "User consent: could not be read ($($_.Exception.Message))" }
try {
  $acr = Invoke-MgGraphRequest -Method GET -Uri 'https://graph.microsoft.com/v1.0/policies/adminConsentRequestPolicy' -ErrorAction Stop
  "Admin consent requests (users can ask an admin to approve an app): $(if ($acr.isEnabled) { 'on' } else { 'off' })"
} catch { "Admin consent requests: could not be read ($($_.Exception.Message))" }

"`n=== 5. Summary ==="
"Apps scored: $(@($rows).Count). Scored above 0: $($ranked.Count). Scored 0 (not listed): $(@($rows).Count - $ranked.Count)."
"Names withheld in this output: $hidden. Their scores are counted above."
$topNames = if ($ranked) { (@($ranked | Where-Object { $_.Score -eq $ranked[0].Score }) | ForEach-Object App) -join ', ' }
"Highest score: $(if ($ranked) { "$($ranked[0].Score) ($topNames)" } else { 'none' })"

# Private copy with every real name. It stays in your reports folder and is never published.
New-Item -ItemType Directory -Path "$HOME\tenant-data\reports" -Force | Out-Null
$csv = "$HOME\tenant-data\reports\risky-apps-full.csv"
$sorted |
  Select-Object RealName, App, Score, @{ n = 'Why'; e = { $_.Why -join ' | ' } } |
  Export-Csv $csv -NoTypeInformation -Encoding utf8
"Private copy with all real names: $csv"
Disconnect-MgGraph | Out-Null
