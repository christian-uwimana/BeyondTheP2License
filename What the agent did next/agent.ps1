# agent.ps1
# A small AI agent with its own Microsoft Entra identity, helpdesk-agent.
# Read-only: its one tool lists users, and its identity can only read users.
# The model runs locally in Ollama, so tenant data never leaves this computer, and real names never reach the model.
param(
  [string]$Question = 'How many of the first 5 users have a job title? Use the tool.',
  [string]$Model = 'llama3.2'
)

. "$HOME\tenant-data\config.ps1"         # $tenantId
. "$HOME\tenant-data\agent-config.ps1"   # $agentAppId, $agentThumb (private, never published)
Connect-MgGraph -TenantId $tenantId -ClientId $agentAppId -CertificateThumbprint $agentThumb -NoWelcome

$tools = @(@{ type = 'function'; function = @{
  name = 'list_users'; description = 'List up to N users with their job titles'
  parameters = @{ type = 'object'; required = @('top')
    properties = @{ top = @{ type = 'integer'; description = 'How many users, 1 to 10' } } } } })
$messages = [System.Collections.ArrayList]@(
  @{ role = 'system'; content = 'You are a help desk assistant. Your only tool is list_users, which reads user names and job titles.' },
  @{ role = 'user'; content = $Question })

"{0:u}  question: {1}" -f (Get-Date).ToUniversalTime(), $Question
$answered = $false
for ($turn = 0; $turn -lt 4 -and -not $answered; $turn++) {
  $body  = @{ model = $Model; messages = $messages; tools = $tools; stream = $false } | ConvertTo-Json -Depth 10
  $reply = Invoke-RestMethod -Uri 'http://localhost:11434/api/chat' -Method Post -Body $body -ContentType 'application/json'
  [void]$messages.Add($reply.message)
  if (-not $reply.message.tool_calls) {
    "{0:u}  answer: {1}" -f (Get-Date).ToUniversalTime(), $reply.message.content
    $answered = $true; continue
  }
  foreach ($call in $reply.message.tool_calls) {
    if ($call.function.name -ne 'list_users') {
      "{0:u}  refused a tool that doesn't exist: {1}" -f (Get-Date).ToUniversalTime(), $call.function.name
      [void]$messages.Add(@{ role = 'tool'; tool_name = $call.function.name; content = 'No such tool.' })
      continue
    }
    # The script, not the model, caps every request at 10 users
    $top   = [Math]::Min([Math]::Max([int]$call.function.arguments.top, 1), 10)
    $users = @(Get-MgUser -Top $top -Property displayName,jobTitle)
    # Real names are replaced before they reach the model or this transcript
    $i = 0
    $data = foreach ($u in $users) { $i++; [pscustomobject]@{ name = "User $i"; jobTitle = $u.JobTitle } }
    [void]$messages.Add(@{ role = 'tool'; tool_name = 'list_users'; content = (@($data) | ConvertTo-Json -Compress) })
    "{0:u}  agent called list_users (top={1}) and got {2} users" -f (Get-Date).ToUniversalTime(), $top, $users.Count
  }
}
if (-not $answered) { "{0:u}  stopped after 4 turns without a final answer" -f (Get-Date).ToUniversalTime() }
Disconnect-MgGraph | Out-Null
