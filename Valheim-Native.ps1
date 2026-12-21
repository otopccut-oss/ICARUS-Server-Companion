# Native process helpers. A Valheim launch has its own console; only that console
# may receive Ctrl+C. No force-kill, no sending keys to arbitrary desktops.
function Initialize-ValheimNative {
    if('DediDeckValheimNative' -as [type]){return}
    Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Diagnostics;
using System.ComponentModel;
using System.Runtime.InteropServices;
public static class DediDeckValheimNative {
    [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
    private struct STARTUPINFO {
        public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
        public int dwX,dwY,dwXSize,dwYSize,dwXCountChars,dwYCountChars,dwFillAttribute,dwFlags;
        public short wShowWindow,cbReserved2; public IntPtr lpReserved2,hStdInput,hStdOutput,hStdError;
    }
    [StructLayout(LayoutKind.Sequential)]
    private struct PROCESS_INFORMATION {
        public IntPtr hProcess,hThread; public int dwProcessId,dwThreadId;
    }
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
    private static extern bool CreateProcess(string app, StringBuilder command, IntPtr processAttributes, IntPtr threadAttributes,
        bool inheritHandles, uint flags, IntPtr environment, string directory, ref STARTUPINFO startup, out PROCESS_INFORMATION process);
    [DllImport("kernel32.dll",SetLastError=true)] private static extern bool CloseHandle(IntPtr handle);
    [DllImport("kernel32.dll",SetLastError=true)] private static extern bool FreeConsole();
    [DllImport("kernel32.dll",SetLastError=true)] private static extern bool AttachConsole(uint pid);
    [DllImport("kernel32.dll",SetLastError=true)] private static extern bool SetConsoleCtrlHandler(IntPtr handler,bool add);
    [DllImport("kernel32.dll",SetLastError=true)] private static extern bool GenerateConsoleCtrlEvent(uint evt,uint group);
    [DllImport("kernel32.dll",SetLastError=true)] private static extern uint GetConsoleProcessList([Out] uint[] list,uint size);
    // Standard Windows argv quoting: escape backslashes before quotes and at the end.
    public static string Quote(string s) {
        StringBuilder b=new StringBuilder(); b.Append('"'); int slash=0;
        foreach(char c in s) {
            if(c=='\\') { slash++; continue; }
            if(c=='"') { b.Append('\\',slash*2+1); b.Append(c); }
            else { b.Append('\\',slash); b.Append(c); }
            slash=0;
        }
        b.Append('\\',slash*2); b.Append('"'); return b.ToString();
    }
    public static int Launch(string exe, string directory, string[] args) {
        StringBuilder command=new StringBuilder(Quote(exe));
        foreach(string a in args) command.Append(' ').Append(Quote(a));
        STARTUPINFO si=new STARTUPINFO(); si.cb=Marshal.SizeOf(typeof(STARTUPINFO)); si.lpTitle="DediDeck Valheim Server - Ctrl+C to save and stop";
        si.dwFlags=1; si.wShowWindow=2; // STARTF_USESHOWWINDOW, SW_SHOWMINIMIZED
        PROCESS_INFORMATION pi;
        // CREATE_NEW_CONSOLE, no inherited handles; never share the manager console.
        if(!CreateProcess(exe,command,IntPtr.Zero,IntPtr.Zero,false,0x00000010,IntPtr.Zero,directory,ref si,out pi))
            throw new Win32Exception(Marshal.GetLastWin32Error(),"Could not launch Valheim dedicated server.");
        try { return pi.dwProcessId; } finally { CloseHandle(pi.hThread); CloseHandle(pi.hProcess); }
    }
    // Called only in an isolated helper process after path/start-time identity checks.
    public static void RequestCtrlC(int target, long ticks, string expected) {
        using(Process p=Process.GetProcessById(target)) {
            // Hold a handle across the identity check and signal to avoid PID reuse.
            IntPtr retained=p.Handle;
            if(p.HasExited || p.StartTime.ToUniversalTime().Ticks!=ticks ||
               !String.Equals(p.MainModule.FileName,expected,StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Server process identity changed; no signal sent.");
            FreeConsole();
            if(!AttachConsole((uint)target)) throw new Win32Exception(Marshal.GetLastWin32Error(),"Couldn't attach to the dedicated Valheim console.");
            try {
                uint[] list=new uint[16]; uint count=GetConsoleProcessList(list,(uint)list.Length);
                uint own=(uint)Process.GetCurrentProcess().Id;
                if(count!=2 || !((list[0]==(uint)target && list[1]==own)||(list[1]==(uint)target && list[0]==own)) || p.HasExited)
                    throw new InvalidOperationException("The console is not isolated to the verified Valheim process. No signal sent.");
                if(!SetConsoleCtrlHandler(IntPtr.Zero,true)) throw new Win32Exception(Marshal.GetLastWin32Error(),"Couldn't protect the signal helper.");
                if(!GenerateConsoleCtrlEvent(0,0)) throw new Win32Exception(Marshal.GetLastWin32Error(),"Ctrl+C request failed.");
                System.Threading.Thread.Sleep(600);
            } finally { FreeConsole(); }
        }
    }
}
'@
}
function Get-ValheimProcessIdentity([int]$ProcessId,[string]$ExpectedExe){
    try{
        $p=Get-Process -Id $ProcessId -ErrorAction Stop
        if($p.ProcessName -ine 'valheim_server' -or !([string]$p.Path).Equals($ExpectedExe,[StringComparison]::OrdinalIgnoreCase)){return $null}
        [pscustomobject]@{Pid=$p.Id;Ticks=$p.StartTime.ToUniversalTime().Ticks;Path=$p.Path}
    }catch{return $null}
}
function Test-ValheimProcessIdentity($Identity,[string]$ExpectedExe){
    if(!$Identity -or !$Identity.Pid){return $false}
    $now=Get-ValheimProcessIdentity $Identity.Pid $ExpectedExe
    return ($now -and $now.Ticks -eq $Identity.Ticks -and $now.Path -ieq $Identity.Path)
}
function Start-ValheimNativeServer($Layout,$Settings,[string]$LogPath){
    Assert-ValheimLayout $Layout;Assert-ValheimOffline
    if(!(Test-Path -LiteralPath $Layout.Exe -PathType Leaf)){throw 'Install the Valheim dedicated server first.'}
    $s=ConvertTo-ValheimSettings $Settings
    if(@(Get-ValheimPortConflict $s.Port).Count){throw "UDP port $($s.Port) or $($s.Port+1) is already in use. Pick a different base port."}
    $arguments=@(Get-ValheimArguments $Layout $s $LogPath)
    [void][IO.Directory]::CreateDirectory($Layout.Data);[void][IO.Directory]::CreateDirectory($Layout.Logs)
    Initialize-ValheimNative
    Assert-ValheimOffline;Assert-ValheimLayout $Layout
    $previous=[Environment]::GetEnvironmentVariable('SteamAppId','Process')
    try{
        # Match the game's supplied Windows launch environment, not the installer app ID.
        [Environment]::SetEnvironmentVariable('SteamAppId','892970','Process')
        $id=[DediDeckValheimNative]::Launch($Layout.Exe,$Layout.Install,[string[]]$arguments)
    }finally{[Environment]::SetEnvironmentVariable('SteamAppId',$previous,'Process')}
    $identity=Get-ValheimProcessIdentity $id $Layout.Exe
    if(!$identity){throw 'Valheim did not remain identifiable after launch. Check its new console and log. Do not start another server until the process is stopped.'}
    return $identity
}
