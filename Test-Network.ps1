# No external network calls, no firewall changes, no game/server changes.
$ErrorActionPreference='Stop'
foreach($file in @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File)){
    $tokens=$null;$errors=$null
    [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
    if($errors.Count){throw ($file.Name+': '+(($errors|ForEach-Object {$_.Message}) -join '; '))}
}
. (Join-Path $PSScriptRoot 'Network-Core.ps1')
$script:checks=0
function Expect($actual,$expected){if($actual -cne $expected){throw "Expected '$expected'; got '$actual'"};$script:checks++}
function Reject([scriptblock]$action){$rejected=$false;try{& $action|Out-Null}catch{$rejected=$true};if(!$rejected){throw 'Invalid input accepted.'};$script:checks++}
Expect (Get-IPv4Kind '10.0.0.110') 'Private'
Expect (Get-IPv4Kind '172.16.0.1') 'Private'
Expect (Get-IPv4Kind '172.32.0.1') 'Public candidate'
Expect (Get-IPv4Kind '192.168.0.1') 'Private'
Expect (Get-IPv4Kind '100.64.0.1') 'Shared CGNAT range'
Expect (Get-IPv4Kind '100.127.255.255') 'Shared CGNAT range'
Expect (Get-IPv4Kind '100.128.0.1') 'Public candidate'
Expect (Get-IPv4Kind '127.0.0.1') 'Special-use'
Expect (Get-IPv4Kind '192.0.2.2') 'Special-use'
Expect ((Compare-WanAddress '8.8.8.8' '8.8.8.8') -match 'NOT proven') $true
Expect ((Compare-WanAddress '8.8.8.8' '1.1.1.1') -match 'differ') $true
Expect ((Compare-WanAddress '100.64.1.1' '') -match 'CGNAT') $true
Reject {ConvertTo-IPv4 '10.0.0.256'}
Reject {ConvertTo-IPv4 '10.1'}
Expect ((ConvertTo-QueryEndpoint 'example.tun.ply.gg:7251').Address) 'example.tun.ply.gg:7251'
Expect ((ConvertTo-QueryEndpoint '127.0.0.1:27015').Port) 27015
Reject {ConvertTo-QueryEndpoint 'https://example.com:1234'}
Reject {ConvertTo-QueryEndpoint 'example.com:65536'}
Reject {ConvertTo-QueryEndpoint 'example.com:0'}
Reject {ConvertTo-QueryEndpoint 'bad..example:100'}
Reject {ConvertTo-QueryEndpoint '999.0.0.1:27015'}
[byte[]]$request=New-A2SRequest
Expect ([BitConverter]::ToString($request)) 'FF-FF-FF-FF-54-53-6F-75-72-63-65-20-45-6E-67-69-6E-65-20-51-75-65-72-79-00'
Expect (Get-A2SReplyKind ([byte[]]@(255,255,255,255,65,1,2,3,4))) 'Challenge'
Expect (Get-A2SReplyKind ([byte[]]@(255,255,255,255,73,17))) 'Info'
Expect (Get-A2SReplyKind ([byte[]]@(254,255,255,255,0))) 'Split'
Expect (Get-A2SReplyKind ([byte[]]@(255,255,255,255,65,1))) 'Unexpected'
Expect (Get-A2SReplyKind ([byte[]]@(0,0,0,0,73,17))) 'Unexpected'
Write-Host "PASS: PowerShell parse checks and $script:checks network assertions. No real network traffic generated." -ForegroundColor Green
