# watch-audit.ps1
# Question: how soon does a change show up in the audit log, and what does the log say about it?
# Read-only: checks the audit log once a minute and prints each new event from the test, with how long it took to appear.
param([int]$Minutes = 40)

. "$HOME\tenant-data\config.ps1"
Connect-MgGraph -TenantId $tenantId -ClientId $appId -CertificateThumbprint $thumb -NoWelcome

$testUsers   = 'chris.appops', 'chris.jit'                       # sign-in names, shown without the domain
$testTargets = 'payroll-export|Chris \(Just-in-Time Admin\)'
$watchStart  = (Get-Date).ToUniversalTime()
$since       = $watchStart.AddMinutes(-10).ToString('yyyy-MM-ddTHH:mm:ssZ')
$stopAt      = $watchStart.AddMinutes($Minutes)
$seen   = @{}
$rows   = [System.Collections.Generic.List[object]]::new()
$others = 0

"Watching the audit log from {0} for {1} minutes. Leave this window open." -f $watchStart.ToLocalTime().ToString('HH:mm:ss'), $Minutes
while ((Get-Date).ToUniversalTime() -lt $stopAt) {
  try { $events = @(Get-MgAuditLogDirectoryAudit -All -Filter "activityDateTime ge $since" -ErrorAction Stop) }
  catch { "  ({0}) could not read the audit log: {1}" -f (Get-Date).ToString('HH:mm:ss'), $_.Exception.Message; Start-Sleep -Seconds 60; continue }
  $now = (Get-Date).ToUniversalTime()
  foreach ($ev in ($events | Sort-Object ActivityDateTime)) {
    if ($seen.ContainsKey($ev.Id)) { continue }
    $seen[$ev.Id] = $true
    $upn = $ev.InitiatedBy.User.UserPrincipalName
    $who = if ($upn) { ($upn -split '@')[0] } elseif ($ev.InitiatedBy.App.DisplayName) { $ev.InitiatedBy.App.DisplayName } else { 'unknown' }
    $targets = (@($ev.TargetResources | ForEach-Object { $_.DisplayName }) | Where-Object { $_ }) -join ', '
    if ($who -notin $testUsers -and $targets -notmatch $testTargets) { $others++; continue }
    $at  = $ev.ActivityDateTime.ToUniversalTime()
    $lag = if ($at -lt $watchStart) { $null } else { [math]::Round(($now - $at).TotalMinutes, 1) }
    $row = [pscustomobject]@{ Time = $at.ToLocalTime().ToString('HH:mm:ss'); Who = $who; Activity = $ev.ActivityDisplayName
                              Target = $targets; Result = "$($ev.Result)"; SeenWithinMin = $lag }
    $rows.Add($row)
    "{0}  {1,-14} {2}  ->  {3}  ({4})" -f $row.Time, $row.Who, $row.Activity, $row.Target,
      $(if ($null -eq $lag) { 'happened before the watch started' } else { "appeared within $lag min" })
  }
  Start-Sleep -Seconds 60
}

"`n=== Timeline of the test ==="
$rows | Sort-Object Time | Format-Table Time, Who, Activity, Target, Result, SeenWithinMin -AutoSize -Wrap | Out-String -Width 250

"=== Summary ==="
"Events from the test: $($rows.Count). Other events in the same window, not shown: $others."
$timed = @($rows | Where-Object { $null -ne $_.SeenWithinMin })
if ($timed) {
  $m = $timed | Measure-Object SeenWithinMin -Minimum -Maximum -Average
  "Time to appear in the audit log through Microsoft Graph (checked once a minute): fastest {0} min, slowest {1} min, average {2:N1} min." -f $m.Minimum, $m.Maximum, $m.Average
}
Disconnect-MgGraph | Out-Null
