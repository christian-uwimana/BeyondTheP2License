. "$HOME\tenant-data\config.ps1"
Connect-MgGraph -TenantId $tenantId -ClientId $appId -CertificateThumbprint $thumb -NoWelcome
$out = "$HOME\tenant-data\snapshots\$(Get-Date -Format yyyy-MM-dd)"
New-Item -ItemType Directory -Path $out -Force | Out-Null

Get-MgRoleManagementDirectoryRoleAssignment -All -ExpandProperty principal |
  ConvertTo-Json -Depth 6 | Set-Content "$out\role-assignments.json"
Get-MgRoleManagementDirectoryRoleEligibilitySchedule -All |
  ConvertTo-Json -Depth 6 | Set-Content "$out\role-eligibility.json"
Get-MgIdentityConditionalAccessPolicy -All |
  ConvertTo-Json -Depth 10 | Set-Content "$out\ca-policies.json"
Get-MgApplication -All -Property id,appId,displayName,passwordCredentials,keyCredentials |
  ConvertTo-Json -Depth 6 | Set-Content "$out\applications.json"
Get-MgOauth2PermissionGrant -All |
  ConvertTo-Json -Depth 4 | Set-Content "$out\delegated-grants.json"
$graph = Get-MgServicePrincipal -Filter "appId eq '00000003-0000-0000-c000-000000000000'"
Get-MgServicePrincipalAppRoleAssignedTo -ServicePrincipalId $graph.Id -All |
  ConvertTo-Json -Depth 4 | Set-Content "$out\graph-app-permissions.json"
$since = (Get-Date).ToUniversalTime().AddHours(-26).ToString("yyyy-MM-ddTHH:mm:ssZ")
Get-MgAuditLogDirectoryAudit -All -Filter "activityDateTime ge $since" |
  ConvertTo-Json -Depth 8 | Set-Content "$out\audit-last-26h.json"
Disconnect-MgGraph | Out-Null