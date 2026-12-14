# Loaded in Companion.ps1 after the existing Network controls are created.
. (Join-Path $PSScriptRoot 'Network-Core.ps1')
$script:networkWorker=$null
$script:networkWorkDir=$null
$script:networkStarted=[datetime]::MinValue
$script:networkOutput=$null
$script:netWorkerPath=Join-Path $PSScriptRoot 'Network-Worker.ps1'
$script:tunnelProfile=Join-Path $homeDir 'tunnel.json'
function Net-Quote([string]$s){return "'"+$s.Replace("'","''")+"'"}
function Start-NetReport([string]$target=''){
    if($script:networkWorker){throw 'A network test is already running.'}
    if($target){$ep=ConvertTo-QueryEndpoint $target;$target=$ep.Address}
    else{if($wanField.Text.Trim()){[void](ConvertTo-IPv4 ($wanField.Text.Trim()))}}
    $script:networkOutput=if($target){$tunnelResult}else{$diagnosticResult}
    $p=$script:savedPorts
    $cmd='& '+(Net-Quote $script:netWorkerPath)+' -GamePort '+$p[0]+' -QueryPort '+$p[1]
    if($target){$cmd+=' -Endpoint '+(Net-Quote $target)}else{$cmd+=' -Wan '+(Net-Quote ($wanField.Text.Trim()));if($publicCheck.Checked){$cmd+=' -PublicLookup'}}
    $script:networkWorkDir=Join-Path ([IO.Path]::GetTempPath()) ('IcarusNet_'+[guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $script:networkWorkDir|Out-Null
    try{
        $encoded=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
        $script:networkWorker=Start-Process -FilePath "$PSHOME\powershell.exe" -ArgumentList "-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand $encoded" -WindowStyle Hidden -RedirectStandardOutput (Join-Path $script:networkWorkDir 'result.txt') -RedirectStandardError (Join-Path $script:networkWorkDir 'error.txt') -PassThru
        $script:networkStarted=Get-Date
        $script:networkOutput.Text='Testing... The server remains untouched.'
        $scanBtn.Enabled=$false;$tunnelTestBtn.Enabled=$false
    }catch{Remove-Item -LiteralPath $script:networkWorkDir -Recurse -Force -ErrorAction SilentlyContinue;$script:networkWorkDir=$null;throw}
}
function Stop-NetReport {
    if($script:networkWorker){try{if(!$script:networkWorker.HasExited){$script:networkWorker.Kill();[void]$script:networkWorker.WaitForExit(2000)}}catch{};$script:networkWorker.Dispose();$script:networkWorker=$null}
    if($script:networkWorkDir){Remove-Item -LiteralPath $script:networkWorkDir -Recurse -Force -ErrorAction SilentlyContinue;$script:networkWorkDir=$null}
    $scanBtn.Enabled=$true;$tunnelTestBtn.Enabled=$true
}
function Update-NetReport {
    if(!$script:networkWorker){return}
    if($script:networkWorker.HasExited){
        try{
            $out=Get-Content -LiteralPath (Join-Path $script:networkWorkDir 'result.txt') -Raw -ErrorAction SilentlyContinue
            $err=Get-Content -LiteralPath (Join-Path $script:networkWorkDir 'error.txt') -Raw -ErrorAction SilentlyContinue
            $script:networkOutput.Text=([string]$out+"`r`n"+[string]$err).Trim()
            if(!$script:networkOutput.Text){$script:networkOutput.Text='No report returned; check Windows PowerShell and try again.'}
            if($script:networkWorker.ExitCode -ne 0){$script:networkOutput.AppendText("`r`nDiagnostic worker exited with code $($script:networkWorker.ExitCode).")}
        }finally{Stop-NetReport}
    }elseif(((Get-Date)-$script:networkStarted).TotalSeconds -gt 50){$script:networkOutput.Text='Diagnostic timed out. Only the diagnostic worker was stopped; the server is unchanged.';Stop-NetReport}
}
function New-ReportBox($parent,$x,$y,$w,$h){$c=New-Object Windows.Forms.TextBox;$c.Multiline=$true;$c.ReadOnly=$true;$c.ScrollBars='Vertical';$c.WordWrap=$true;$c.SetBounds($x,$y,$w,$h);$c.BackColor=$panel;$c.ForeColor=$ink;$c.Font=New-Object Drawing.Font('Consolas',10);$parent.Controls.Add($c);return $c}
[void](Label $diag 'NETWORK INTELLIGENCE / read-only diagnostics' 18 12 810 32 14 $gold)
[void](Label $diag 'Router WAN IPv4 (optional)' 18 54 230 24);$wanField=Field $diag '' 252 52 220
$publicCheck=Check $diag 'Look up public IP via ipify.org' 490 50 340 $false
[void](Label $diag 'Read the Internet/WAN address in your router, not the local gateway. Public lookup is opt-in.' 18 84 810 24 10 $muted)
$scanBtn=Button $diag 'Run diagnostics' 18 116 190 {Start-NetReport}
[void](Button $diag 'Copy report' 222 116 180 {if($diagnosticResult.Text){[Windows.Forms.Clipboard]::SetText($diagnosticResult.Text)}})
[void](Button $diag 'Open router gateway' 416 116 210 { $c=Get-NetIPConfiguration|Where-Object {$_.IPv4DefaultGateway -and $_.IPv4Address}|Select-Object -First 1;if(!$c){throw 'No IPv4 gateway detected.'};$g=ConvertTo-IPv4 ([string](@($c.IPv4DefaultGateway)[0].NextHop));Start-Process ('http://'+$g.ToString()) })
$diagnosticResult=New-ReportBox $diag 18 168 812 242
$diagnosticResult.Text='Start the dedicated server, then run diagnostics. A local response is not proof of Internet access.'
[void](Label $diag 'Reports contain IP addresses; review before posting publicly. No passwords are included.' 18 414 812 25 10 $muted)
[void](Label $tunnel 'PLAYIT / optional discovery tunnel' 18 12 812 32 14 $gold)
[void](Button $tunnel 'Download agent' 18 52 190 {Start-Process 'https://playit.gg/download/windows'})
[void](Button $tunnel 'Open dashboard' 222 52 190 {Start-Process 'https://playit.gg/account/agents'})
[void](Button $tunnel 'Official ICARUS guide' 426 52 200 {Start-Process 'https://playit.gg/support/icarus-dedicated-server-windows/'})
[void](Button $tunnel 'Launch installed agent' 638 52 192 { $d=New-Object Windows.Forms.OpenFileDialog;$d.Filter='Playit executable (*.exe)|*.exe';try{if($d.ShowDialog() -eq 'OK'){if([IO.Path]::GetFileName($d.FileName) -notmatch '^playit.*\.exe$'){throw 'Select your installed Playit executable.'};Start-Process -FilePath $d.FileName -WorkingDirectory (Split-Path -Parent $d.FileName)}}finally{$d.Dispose()} })
$agentLabel=Label $tunnel 'Agent process: checking...' 18 98 810 26 10 $muted
$guideLabel=Label $tunnel 'Create UDP (protocol), 1 port. Local target: this PC, saved query port. Keep the agent and server running.' 18 125 810 46 11
[void](Label $tunnel 'Public endpoint (host:port)' 18 174 225 25);$endpointField=Field $tunnel '' 250 174 580
if(Test-Path -LiteralPath $script:tunnelProfile){try{$tp=Get-Content -LiteralPath $script:tunnelProfile -Raw|ConvertFrom-Json;$endpointField.Text=(ConvertTo-QueryEndpoint ([string]$tp.Endpoint)).Address}catch{}}
[void](Button $tunnel 'Save endpoint' 18 211 190 { $ep=ConvertTo-QueryEndpoint $endpointField.Text;@{Endpoint=$ep.Address}|ConvertTo-Json|Set-Content -LiteralPath $script:tunnelProfile -Encoding UTF8;$endpointField.Text=$ep.Address;Msg 'Endpoint saved on this PC only.' })
[void](Button $tunnel 'Copy invite' 222 211 190 { $ep=ConvertTo-QueryEndpoint $endpointField.Text;[Windows.Forms.Clipboard]::SetText($ep.Address);Msg 'Copied. Friends add this address in Steam > View > Game Servers > Favorites, then join from ICARUS Favorites. Share the join password separately.' })
$tunnelTestBtn=Button $tunnel 'Test discovery' 426 211 190 { $ep=ConvertTo-QueryEndpoint $endpointField.Text;Start-NetReport $ep.Address }
[void](Button $tunnel 'Copy test report' 630 211 200 {if($tunnelResult.Text){[Windows.Forms.Clipboard]::SetText($tunnelResult.Text)}})
$tunnelResult=New-ReportBox $tunnel 18 263 812 142
$tunnelResult.Text='Paste the assigned Playit public endpoint, then test. Discovery latency is not in-game latency. Remote friends must still join to confirm.'
[void](Label $tunnel 'No agent keys are stored. Agent registration and tunnel creation remain in the official Playit dashboard.' 18 412 812 30 10 $muted)
function Refresh-TunnelStatus {
    $agents=@(Get-Process -Name '*playit*' -ErrorAction SilentlyContinue)
    $agentLabel.Text=if($agents.Count){'Agent process detected. Confirm ONLINE in Playit dashboard.'}else{'No Playit process detected. Start agent or check service/dashboard.'}
    $guideLabel.Text='Create UDP (protocol), 1 port. Local target: this PC, UDP '+$script:savedPorts[1]+'. Keep agent and server running. Steam Relay handles gameplay per Playit guide.'
}
$networkTimer=New-Object Windows.Forms.Timer;$networkTimer.Interval=750;$networkTimer.Add_Tick({try{Update-NetReport}catch{if($script:networkOutput){$script:networkOutput.Text=$_.Exception.Message};Stop-NetReport}});$networkTimer.Start()
$form.Add_FormClosed({$networkTimer.Stop();Stop-NetReport;$networkTimer.Dispose()})
