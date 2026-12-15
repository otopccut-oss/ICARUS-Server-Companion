# Disposable fixtures only. No live game, processes, UI notifications or network traffic.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Session-Core.ps1')
. (Join-Path $PSScriptRoot 'Automation-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
$now=[datetime]'2026-01-01T12:00:00'
Expect ((Format-SessionDuration 3661) -eq '01h 01m 01s') 'Hours and minutes'
Expect ((Format-SessionDuration 90061) -eq '1d 01h 01m 01s') 'Multi-day uptime'
foreach($bad in @($null,-1,[double]::NaN,[double]::PositiveInfinity,315360001)){Expect ((Format-SessionDuration $bad) -eq 'Unavailable') 'Invalid duration not invented'}
$launcher=[pscustomobject]@{Id=10;Path='C:\Fixture\Server\IcarusServer.exe';ProcessName='IcarusServer';StartTime=$now.AddHours(-2)}
$worker=[pscustomobject]@{Id=11;Path='C:\Fixture\Server\Icarus\Binaries\Win64\IcarusServer-Win64-Shipping.exe';ProcessName='IcarusServer-Win64-Shipping';StartTime=$now.AddHours(-1)}
$other=[pscustomobject]@{Id=12;Path='C:\Fixture\ServerOther\IcarusServer.exe';ProcessName='IcarusServer';StartTime=$now.AddHours(-3)}
$s=Get-SessionServer @($launcher,$worker,$other) 'c:\fixture\server' $now
Expect ($s.Seconds -eq 3600 -and $s.Key.StartsWith('11:')) 'Prefer real worker in selected installation'
Expect (!(Get-SessionServer @($other) 'C:\Fixture\Server' $now)) 'Other install ignored'
Expect (!(Get-SessionServer @($worker,$worker) 'C:\Fixture\Server' $now)) 'Ambiguous workers refused'
Expect (!(Get-SessionServer @() 'C:\Fixture\Server' $now)) 'Stopped server has no uptime'
[byte[]]$packet=@(255,255,255,255,68,2,0)+[Text.Encoding]::UTF8.GetBytes("Fixture A`0")+@(0,0,0,0)+[BitConverter]::GetBytes([single]3661)+@(1)+[Text.Encoding]::UTF8.GetBytes("Fixture B`0")+@(0,0,0,0)+[BitConverter]::GetBytes([single]::NaN)
$parsed=Read-AutoQuery $packet 'Players'
Expect ($parsed.Count -eq 2 -and $parsed.Sessions[0].Seconds -eq 3661 -and $null -eq $parsed.Sessions[1].Seconds) 'A2S durations retained; invalid duration unknown'
$sample=[pscustomobject]@{Count=2;Complete=$true;At=$now;Sessions=$parsed.Sessions}
$text=Get-SessionPlayerText $sample $now
Expect ($text -match 'Fixture A.*01h 01m 01s' -and $text -match 'Fixture B.*Unavailable') 'Current player snapshot renders reported time only'
Expect ((Get-SessionPlayerText $sample $now.AddSeconds(76)) -match 'expired') 'Expired snapshot refused'
$sample.Complete=$false;Expect ((Get-SessionPlayerText $sample $now) -match 'incomplete') 'Incomplete names refused'
$r=New-SessionReminderState
Expect (!(Update-SessionReminderState $r $false 's1' 'Present')) 'Reminder opt-in required'
Expect (!(Update-SessionReminderState $r $true 's1' 'Absent')) 'No notification on startup without game'
Expect (!(Update-SessionReminderState $r $true 's1' 'Present')) 'Observed game arms reminder'
Expect (!(Update-SessionReminderState $r $true 's1' 'Absent')) 'First absent sample defers'
Expect (Update-SessionReminderState $r $true 's1' 'Absent') 'Second absent sample triggers once'
Expect (!(Update-SessionReminderState $r $true 's1' 'Absent')) 'No repeated notification'
[void](Update-SessionReminderState $r $true 's1' 'Present')
Expect (!(Update-SessionReminderState $r $true 's2' 'Absent')) 'Changed server resets reminder'
[void](Update-SessionReminderState $r $true 's2' 'Present')
Expect (!(Update-SessionReminderState $r $true '' 'Absent')) 'Stopped or unverified server never notifies'
[void](Update-SessionReminderState $r $true 's2' 'Present')
[void](Update-SessionReminderState $r $true 's2' 'Absent')
[void](Update-SessionReminderState $r $true 's2' 'Unknown')
Expect (!(Update-SessionReminderState $r $true 's2' 'Absent')) 'Unknown detection clears arming'
Write-Host "Passed $script:passed session checks. No live processes or network used."
