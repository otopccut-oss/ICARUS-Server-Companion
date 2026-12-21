# Native window chrome, shared by DediDeck's WPF shell and dialogs.
# No custom non-client area: system caption buttons, dragging and snap remain.
# Older Windows versions or disabled DWM can fall back to ordinary captions.
function ConvertTo-DediDeckColorRef($Color){
    return ([int]$Color.R -bor ([int]$Color.G -shl 8) -bor ([int]$Color.B -shl 16))
}
function Get-DediDeckChromePalette($Window){
    $bg=$Window.TryFindResource('AppBg')
    $fg=$Window.TryFindResource('TextBrush')
    if($bg -isnot [Windows.Media.SolidColorBrush] -or $fg -isnot [Windows.Media.SolidColorBrush]){return $null}
    $c=$bg.Color
    $luma=0.2126*[double]$c.R+0.7152*[double]$c.G+0.0722*[double]$c.B
    [pscustomobject]@{
        Dark=($luma -lt 128)
        Caption=(ConvertTo-DediDeckColorRef $c)
        Text=(ConvertTo-DediDeckColorRef $fg.Color)
    }
}
function Initialize-DediDeckNativeChrome {
    if('DediDeckNativeChrome' -as [type]){return $true}
    if($script:dedideckNativeChromeUnavailable){return $false}
    try{
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class DediDeckNativeChrome {
    [DllImport("dwmapi.dll")] private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribute, ref int value, int size);
    private static int Set(IntPtr hwnd, int attribute, int value) {
        return DwmSetWindowAttribute(hwnd, attribute, ref value, sizeof(int));
    }
    public static void Apply(IntPtr hwnd, bool dark, int caption, int text, bool systemHighContrast) {
        if (hwnd == IntPtr.Zero) return;
        int immersive = dark && !systemHighContrast ? 1 : 0;
        // Current immersive-dark attribute; retain compatibility with older builds.
        if (Set(hwnd, 20, immersive) != 0) Set(hwnd, 19, immersive);
        // Explicit caption/text colours are supported on Windows 11 (22000+).
        // Unsupported attributes are ignored; immersive dark mode is the fallback.
        // -1 = DWMWA_COLOR_DEFAULT, allowing Windows high contrast to take over.
        Set(hwnd, 35, systemHighContrast ? -1 : caption);
        Set(hwnd, 36, systemHighContrast ? -1 : text);
    }
}
'@
        return $true
    }catch{$script:dedideckNativeChromeUnavailable=$true;return $false}
}
function Set-DediDeckWindowChrome($Window){
    if(!$Window){return}
    try{
        $helper=New-Object Windows.Interop.WindowInteropHelper($Window)
        if($helper.Handle -eq [IntPtr]::Zero){return}
        $palette=Get-DediDeckChromePalette $Window
        if($palette -and (Initialize-DediDeckNativeChrome)){
            [DediDeckNativeChrome]::Apply($helper.Handle,$palette.Dark,$palette.Caption,$palette.Text,[Windows.SystemParameters]::HighContrast)
        }
    }catch{} # Presentation-only best effort: never block a window or action.
}
function Register-DediDeckWindowChrome($Window){
    if(!$Window){return}
    try{
        # SourceInitialized runs when the HWND is ready, before the modal appears.
        $Window.Add_SourceInitialized({param($sender,$e)Set-DediDeckWindowChrome $sender})
        Set-DediDeckWindowChrome $Window
    }catch{}
}
