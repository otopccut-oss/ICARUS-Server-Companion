# Windows PowerShell 5.1 / x64. No GUI dependencies or automatic writes.
function Get-CompanionTopology {
    if (![Environment]::Is64BitProcess) { throw '64-bit PowerShell required for CPU affinity.' }
    if (!('IcarusCompanion.CpuTopology' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace IcarusCompanion {
    public sealed class CoreInfo { public int EfficiencyClass; public int Group; public long Mask; }
    public static class CpuTopology {
        [DllImport("kernel32.dll", SetLastError=true)]
        static extern bool GetLogicalProcessorInformationEx(int relation, IntPtr buffer, ref uint length);
        [DllImport("kernel32.dll")] static extern ushort GetActiveProcessorGroupCount();
        public static CoreInfo[] Read() {
            if (IntPtr.Size != 8 || GetActiveProcessorGroupCount() != 1)
                throw new NotSupportedException("Affinity requires x64 and one processor group.");
            uint length=0;
            GetLogicalProcessorInformationEx(0, IntPtr.Zero, ref length);
            if (length==0 || length>1048576) throw new Win32Exception(Marshal.GetLastWin32Error());
            IntPtr buffer=Marshal.AllocHGlobal((int)length);
            try {
                if (!GetLogicalProcessorInformationEx(0,buffer,ref length)) throw new Win32Exception(Marshal.GetLastWin32Error());
                var cores=new List<CoreInfo>(); int offset=0;
                while (offset<(int)length) {
                    if ((int)length-offset<48) throw new InvalidOperationException("Truncated CPU topology.");
                    IntPtr p=IntPtr.Add(buffer,offset); int size=Marshal.ReadInt32(p,4);
                    if (Marshal.ReadInt32(p)!=0 || size<48 || size>(int)length-offset || Marshal.ReadInt16(p,30)!=1)
                        throw new InvalidOperationException("Unsupported CPU topology record.");
                    cores.Add(new CoreInfo { EfficiencyClass=Marshal.ReadByte(p,9), Group=Marshal.ReadInt16(p,40), Mask=Marshal.ReadInt64(p,32) });
                    offset+=size;
                }
                return cores.ToArray();
            } finally { Marshal.FreeHGlobal(buffer); }
        }
    }
}
'@
    }
    @([IcarusCompanion.CpuTopology]::Read())
}
function Get-BitCount([long]$Mask) {
    $bits=0;for($i=0;$i -lt 64;$i++){if(($Mask -band ([long]1 -shl $i)) -ne 0){$bits++}};return $bits
}
function Get-CpuProfiles($Cores) {
    $all=[long]0;$fast=[long]0;$efficient=[long]0
    if(!@($Cores).Count){throw 'No CPU topology data.'}
    foreach($c in $Cores){if($c.Group -ne 0 -or !$c.Mask -or ($all -band [long]$c.Mask)){throw 'Invalid or multi-group CPU topology.'};$all=$all -bor [long]$c.Mask}
    $classes=@($Cores|ForEach-Object{[int]$_.EfficiencyClass}|Sort-Object -Unique)
    $balanced=[long]0;$gaming=[long]0;$pCount=0;$eCount=0
    if($classes.Count -eq 2){
        $p=@($Cores|Where-Object{$_.EfficiencyClass -eq $classes[1]}|Sort-Object Mask)
        $e=@($Cores|Where-Object{$_.EfficiencyClass -eq $classes[0]})
        foreach($c in $p){$fast=$fast -bor [long]$c.Mask};foreach($c in $e){$efficient=$efficient -bor [long]$c.Mask}
        $pCount=$p.Count;$eCount=$e.Count;$gaming=$efficient;$balanced=$efficient
        if($p.Count -ge 2){$take=[int][Math]::Floor($p.Count/2);for($i=0;$i -lt $take;$i++){$balanced=$balanced -bor [long]$p[$i].Mask}}else{$balanced=0}
        if((Get-BitCount $gaming) -lt 2){$gaming=0}
    }
    [pscustomobject]@{All=$all;Balanced=$balanced;Gaming=$gaming;Fast=$fast;Efficient=$efficient;Physical=@($Cores).Count;Logical=(Get-BitCount $all);FastCores=$pCount;EfficientCores=$eCount;Hybrid=($classes.Count -eq 2)}
}
# Conservative public-beta eligibility: efficiency classes alone are not a vendor-independent
# guarantee of P/E-core semantics. Other vendors and ambiguous topology remain on Windows scheduling.
function Get-CpuSchedulingSupport($Profiles,[string[]]$Manufacturers) {
    $vendors=@($Manufacturers | Where-Object { $_ } | Sort-Object -Unique)
    if(!$Profiles){return [pscustomobject]@{Supported=$false;Reason='CPU topology unavailable or unsupported. Standard Windows scheduling; no affinity changes.'}}
    if(!$Profiles.Hybrid){return [pscustomobject]@{Supported=$false;Reason='No supported hybrid topology detected. Standard Windows scheduling; no affinity changes.'}}
    if($vendors.Count -ne 1 -or $vendors[0] -ne 'GenuineIntel'){return [pscustomobject]@{Supported=$false;Reason='Hybrid affinity has not been validated for this CPU vendor. Standard Windows scheduling; no affinity changes.'}}
    if(!$Profiles.Gaming -or !$Profiles.Balanced -or !$Profiles.Fast -or !$Profiles.Efficient){return [pscustomobject]@{Supported=$false;Reason='Insufficient supported core allocation. Standard Windows scheduling; no affinity changes.'}}
    return [pscustomobject]@{Supported=$true;Reason='Supported Intel hybrid topology detected. Windows scheduling is the default; E-core optimization is optional.'}
}
function Get-ProfileMask($Profiles,[string]$Profile,[long]$Original) {
    switch($Profile){'Default'{return $Original};'Balanced'{$mask=[long]$Profiles.Balanced};'Gaming Priority'{$mask=[long]$Profiles.Gaming};default{throw 'Unknown CPU profile.'}}
    if(!$mask){throw 'This CPU topology does not support the selected profile.'}
    # Never broaden an existing process restriction; reject instead of silently trimming.
    if(($mask -band $Original) -ne $mask){throw 'Existing process CPU restriction conflicts with this profile.'}
    return $mask
}
function Get-ProcessKey($Process){'{0}:{1}' -f $Process.Id,$Process.StartTime.ToUniversalTime().Ticks}
function Get-RecoveryDecision([bool]$Enabled,[bool]$Intentional,[bool]$Verified,[bool]$ExitKnown,[int]$ExitCode,[int]$Attempts,[bool]$ContextUnchanged){
    if(!$Enabled -or $Intentional -or !$Verified -or !$ExitKnown -or $ExitCode -eq 0 -or !$ContextUnchanged){return 'NoRestart'}
    if($Attempts -ge 2){return 'Limit'}
    return 'Schedule'
}
