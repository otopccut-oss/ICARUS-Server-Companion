. (Join-Path $PSScriptRoot 'WindowChrome.ps1')
# Local, presentation-only help. Never uses input values or credentials.
function Set-DediDeckContextTip($Window,$Element,[string]$Description) {
    if(!$Element -or [string]::IsNullOrWhiteSpace($Description)){return}
    $body=New-Object Windows.Controls.TextBlock
    $body.Text=$Description;$body.TextWrapping='Wrap';$body.MaxWidth=340;$body.FontSize=[Math]::Max(13.0,$Window.FontSize)
    $tip=New-Object Windows.Controls.ToolTip
    $tip.Content=$body;$tip.Padding=[Windows.Thickness]::new(12)
    $tip.BorderThickness=[Windows.Thickness]::new(1)
    $style=$Window.TryFindResource('HelpToolTip');if($style -is [Windows.Style]){$tip.Style=$style}
    $fg=$Window.TryFindResource('TextBrush');if($fg -is [Windows.Media.Brush]){$body.Foreground=$fg;$tip.Foreground=$fg}
    $bg=$Window.TryFindResource('CardBg');if($bg -is [Windows.Media.Brush]){$tip.Background=$bg}
    $border=$Window.TryFindResource('AccentBrush');if($border -is [Windows.Media.Brush]){$tip.BorderBrush=$border}
    $Element.ToolTip=$tip
    [Windows.Controls.ToolTipService]::SetInitialShowDelay($Element,450)
    [Windows.Controls.ToolTipService]::SetShowDuration($Element,18000)
    [Windows.Controls.ToolTipService]::SetShowOnDisabled($Element,$true)
    [Windows.Automation.AutomationProperties]::SetHelpText($Element,$Description)
}
function Initialize-ContextTips($Window) {
    # Use explicitly declared help strings, including those on disabled controls.
    $queue=New-Object 'System.Collections.Generic.Queue[System.Windows.DependencyObject]'
    $queue.Enqueue($Window)
    while($queue.Count -gt 0){
        $node=$queue.Dequeue()
        if($node -is [Windows.FrameworkElement] -and $node.ToolTip -is [string]){
            try{Set-DediDeckContextTip $Window $node $node.ToolTip}catch{} # Static XAML help remains the fallback.
        }
        foreach($child in [Windows.LogicalTreeHelper]::GetChildren($node)){
            if($child -is [Windows.DependencyObject]){$queue.Enqueue($child)}
        }
    }
}

# Shared window presentation, after the caller has applied the correct theme.
function Initialize-DediDeckWindowPresentation($Window){
    Initialize-ContextTips $Window
    Register-DediDeckWindowChrome $Window
}
