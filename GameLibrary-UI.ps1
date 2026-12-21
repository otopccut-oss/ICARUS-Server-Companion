# Selecting a catalogue item is read-only; Continue explicitly enters an implemented game.
if(!(Get-Command Get-DediDeckGameCatalog -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'GameCatalog-Core.ps1')}
if(!(Get-Command Initialize-ContextTips -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'ContextTips.ps1')}

if(!(Get-Command Assert-ValheimOrdinaryPath -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'Valheim-Core.ps1')}

function Get-GameLibraryArtPath([string]$Id){
    if($Id -cnotin @('icarus','valheim','windrose','minecraft-java','minecraft-bedrock')){throw 'Invalid game thumbnail identifier.'}
    $base=if($script:gameLibraryArtworkBase){$script:gameLibraryArtworkBase}else{$env:LOCALAPPDATA}
    Join-Path (Join-Path $base 'DediDeck\Artwork') ($Id+'.png')
}
function Assert-GameLibraryArtPath([string]$Path){
    if(!(Get-Command Assert-ValheimOrdinaryPath -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'Valheim-Core.ps1')}
    [void](Assert-ValheimOrdinaryPath $Path)
}
function Read-GameLibraryLocalImage([string]$Path){
    Assert-GameLibraryArtPath $Path
    $f=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($f.PSIsContainer -or $f.Length -gt 8MB -or $f.Extension -notin @('.png','.jpg','.jpeg')){throw 'Select a PNG or JPEG no larger than 8 MiB.'}
    $stream=[IO.File]::OpenRead($Path)
    try{
        $decoder=[Windows.Media.Imaging.BitmapDecoder]::Create($stream,[Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,[Windows.Media.Imaging.BitmapCacheOption]::OnDemand)
        if($decoder -isnot [Windows.Media.Imaging.PngBitmapDecoder] -and $decoder -isnot [Windows.Media.Imaging.JpegBitmapDecoder]){throw 'Only PNG and JPEG artwork is supported.'}
        $frame=$decoder.Frames[0]
        if($frame.PixelWidth -lt 32 -or $frame.PixelHeight -lt 32 -or $frame.PixelWidth -gt 6000 -or $frame.PixelHeight -gt 6000 -or ([long]$frame.PixelWidth*$frame.PixelHeight) -gt 20000000){throw 'Artwork must be 32–6000 pixels per side and at most 20 megapixels.'}
        # Normalize to a modest local PNG, without retaining source file metadata.
        $scale=[Math]::Min(1.0,([double]640 / [Math]::Max($frame.PixelWidth,$frame.PixelHeight)))
        $scaled=[Windows.Media.Imaging.TransformedBitmap]::new($frame,[Windows.Media.ScaleTransform]::new($scale,$scale))
        $format=[Windows.Media.Imaging.FormatConvertedBitmap]::new($scaled,[Windows.Media.PixelFormats]::Bgra32,$null,0.0)
        $stride=$format.PixelWidth*4;$pixels=New-Object byte[] ($stride*$format.PixelHeight)
        $format.CopyPixels($pixels,$stride,0)
        $result=[Windows.Media.Imaging.BitmapSource]::Create($format.PixelWidth,$format.PixelHeight,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$pixels,$stride)
        $result.Freeze();return $result
    }finally{$stream.Dispose()}
}
function Set-GameLibraryLocalArtwork([string]$Id,[string]$Source){
    $dest=Get-GameLibraryArtPath $Id;Assert-GameLibraryArtPath $dest
    $bitmap=Read-GameLibraryLocalImage $Source
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $dest))
    $temp=$dest+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try{
        Assert-GameLibraryArtPath $temp
        $e=New-Object Windows.Media.Imaging.PngBitmapEncoder
        $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
        $stream=[IO.File]::Open($temp,[IO.FileMode]::CreateNew)
        try{$e.Save($stream)}finally{$stream.Dispose()}
        Assert-GameLibraryArtPath $dest
        if(Test-Path -LiteralPath $dest){[IO.File]::Replace($temp,$dest,[NullString]::Value)}else{[IO.File]::Move($temp,$dest)}
    }finally{if(Test-Path -LiteralPath $temp){[IO.File]::Delete($temp)}}
    if($script:gameLibraryArt){$script:gameLibraryArt.Remove($Id)}
}
# Bundled original PNG bytes are carried as base64 text to remain compatible with legacy ZIP validation.
function Get-BundledGameArtworkBytes([string]$Key){
    switch -CaseSensitive ($Key){
        'atlas'{$name='GameLibraryArtwork.txt';$expected='F94F521F613653C6D9827B5C037641584FB339B315577DDE64B96ECE640AA436'}
        'minecraft-java'{$name='MinecraftLibraryArtwork.txt';$expected='87A0AF0E520133E1AD52BC5A669605C798C320FFD67ADB8BB4A77AB5410CDFBB'}
        'minecraft-bedrock'{$name='BedrockLibraryArtwork.txt';$expected='7D183E03067C45FD38750AB8ADF689BC1562D1D0272BD5A8D42364C6580C795A'}
        default{throw 'Unsupported bundled artwork key.'}
    }
    $file=Join-Path $PSScriptRoot $name
    if((Get-Item -LiteralPath $file -ErrorAction Stop).Length -gt 8MB){throw 'Bundled artwork exceeds limit.'}
    $bytes=[Convert]::FromBase64String([IO.File]::ReadAllText($file).Trim())
    if($bytes.Length -lt 32 -or $bytes.Length -gt 5MB){throw 'Bundled artwork size invalid.'}
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$hash=[BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','')}finally{$sha.Dispose()}
    if($hash -ine $expected){throw 'Bundled artwork integrity mismatch.'}
    return ,$bytes
}
function Read-BundledGameArtwork([string]$Key){
    $bytes=Get-BundledGameArtworkBytes $Key
    $stream=[IO.MemoryStream]::new([byte[]]$bytes,$false)
    try{
        $decoder=[Windows.Media.Imaging.BitmapDecoder]::Create($stream,[Windows.Media.Imaging.BitmapCreateOptions]::None,[Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        if($decoder -isnot [Windows.Media.Imaging.PngBitmapDecoder]){throw 'Bundled artwork is not PNG.'}
        $image=$decoder.Frames[0];$image.Freeze();return $image
    }finally{$stream.Dispose()}
}
function Get-GameLibraryArtwork([string]$Id){
    if(!$script:gameLibraryArt){$script:gameLibraryArt=@{}}
    if($script:gameLibraryArt.ContainsKey($Id)){return $script:gameLibraryArt[$Id]}
    try{
        $local=Get-GameLibraryArtPath $Id
        if(Test-Path -LiteralPath $local -PathType Leaf){try{$custom=Read-GameLibraryLocalImage $local;$script:gameLibraryArt[$Id]=$custom;return $custom}catch{}}
        if($Id -cin @('minecraft-java','minecraft-bedrock')){
            $image=Read-BundledGameArtwork $Id
            $script:gameLibraryArt[$Id]=$image;return $image
        }
        $ids=@('icarus','valheim','windrose');$index=[array]::IndexOf($ids,$Id)
        if($index -lt 0){return $null}
        $atlas=Read-BundledGameArtwork 'atlas'
        $left=[int][Math]::Floor($atlas.PixelWidth*$index/3)
        $right=[int][Math]::Floor($atlas.PixelWidth*($index+1)/3)
        $crop=[Windows.Media.Imaging.CroppedBitmap]::new($atlas,[Windows.Int32Rect]::new($left,0,($right-$left),$atlas.PixelHeight))
        $crop.Freeze();$script:gameLibraryArt[$Id]=$crop
        return $crop
    }catch{return $null}
}
function Get-GameResearchCandidates {
    # Names and broad genres only; spreadsheet app IDs/login values are not operational metadata.
    try{
        $doc=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'GameResearchCandidates.json') -Raw -Encoding UTF8|ConvertFrom-Json
        foreach($r in @($doc.Candidates)){
            if($r.Name -and $r.Genre){[pscustomobject]@{Name=[string]$r.Name;Genre=[string]$r.Genre}}
        }
    }catch{}
}
function Update-GameResearchList($Window){
    $list=$Window.FindName('ResearchList');$list.Items.Clear()
    $q=$Window.FindName('ResearchSearch').Text.Trim()
    $all=@(Get-GameResearchCandidates)
    foreach($r in $all){
        if(!$q -or ($r.Name+' '+$r.Genre).IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -ge 0){
            $text=New-GameLibraryText ($r.Name+'  —  '+$r.Genre) 'TextBrush' 13
            [void]$list.Items.Add($text)
        }
    }
    $Window.FindName('ResearchCount').Text=('{0} of {1} unverified research titles' -f $list.Items.Count,$all.Count)
}
function Switch-GameResearchView($Window){
    $show=$Window.FindName('ResearchPanel').Visibility -ne 'Visible'
    $Window.FindName('ResearchPanel').Visibility=if($show){'Visible'}else{'Collapsed'}
    $Window.FindName('CataloguePanel').Visibility=if($show){'Collapsed'}else{'Visible'}
    $Window.FindName('ResearchToggle').Content=if($show){'Back to games'}else{'Research candidates'}
    if($show){
        $Window.FindName('ContinueGame').IsEnabled=$false
        $Window.FindName('ContinueGame').Content='Research only'
        Set-DediDeckContextTip $Window ($Window.FindName('ContinueGame')) 'Research titles are unverified and cannot be activated.'
        Update-GameResearchList $Window
        [void]$Window.FindName('ResearchSearch').Focus()
    }else{Update-GameLibraryDetails $Window;[void]$Window.FindName('GameList').Focus()}
}
function New-GameLibraryText([string]$Text,[string]$Brush,[double]$Size,[bool]$Strong=$false){
    $node=New-Object Windows.Controls.TextBlock
    $node.Text=$Text;$node.FontSize=$Size;$node.TextWrapping='Wrap'
    $node.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$Brush)
    if($Strong){$node.FontWeight='SemiBold'}
    return $node
}
function Update-GameLibraryDetails($Window){
    $selected=$Window.FindName('GameList').SelectedItem
    $button=$Window.FindName('ContinueGame')
    if($Window.FindName('ResearchPanel').Visibility -eq 'Visible'){$button.IsEnabled=$false;return}
    if(!$selected){$button.IsEnabled=$false;$button.Content='Select a game';$Window.FindName('DetailsPane').Visibility='Hidden';return}
    $Window.FindName('DetailsPane').Visibility='Visible'
    # Re-resolve the stable ID; the item never carries executable code or paths.
    $game=Get-DediDeckGame ([string]$selected.Tag)
    $Window.FindName('DetailArtwork').Source=Get-GameLibraryArtwork $game.Id
    $hasLocal=Test-Path -LiteralPath (Get-GameLibraryArtPath $game.Id) -PathType Leaf
    $Window.FindName('ArtworkNote').Text=if($hasLocal){'Local artwork override (not redistributed).'}else{'Original DediDeck artwork. Optional local publisher artwork.'}
    $Window.FindName('ResetArtwork').IsEnabled=$hasLocal
    $Window.FindName('DetailName').Text=$game.Name
    $Window.FindName('DetailGenre').Text=$game.Genre
    $state=$Window.FindName('DetailStatus')
    $state.Text=if($game.CanManage){$game.Release}else{'Planned support  |  '+$game.Release}
    $state.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$(if($game.CanManage){'AccentBrush'}else{'GoldBrush'}))
    $Window.FindName('DetailOverview').Text=$game.Overview
    $Window.FindName('FeatureHeading').Text=if($game.CanManage){'Available features'}else{'Planned features'}
    $features=$Window.FindName('FeatureList');$features.Children.Clear()
    foreach($description in $game.Capabilities){
        $row=New-Object Windows.Controls.DockPanel
        $row.Margin=[Windows.Thickness]::new(0,0,0,8)
        $bullet=New-GameLibraryText '•' 'AccentBrush' 14 $true
        $bullet.Margin=[Windows.Thickness]::new(0,0,10,0)
        [Windows.Controls.DockPanel]::SetDock($bullet,[Windows.Controls.Dock]::Left)
        [void]$row.Children.Add($bullet)
        [void]$row.Children.Add((New-GameLibraryText $description 'TextBrush' 14))
        [void]$features.Children.Add($row)
    }
    $Window.FindName('DetailNote').Text=$game.LearnMore
    $canEnter=$game.CanManage -and $game.Id -cin @('icarus','valheim','windrose','minecraft-java','minecraft-bedrock')
    $button.IsEnabled=$canEnter
    $button.Content=if($canEnter){'Continue with '+$game.Name}else{'Not available yet'}
    $tip=if($game.Id -ceq 'icarus'){'Return to your ICARUS page without changing server settings.'}elseif($game.Id -cin @('valheim','windrose','minecraft-java','minecraft-bedrock')){'Open the isolated '+$game.Name+' workspace. Running other games can stay online; browsing does not start or install anything.'}else{'This game is a preview only. Installation and management are disabled.'}
    Set-DediDeckContextTip $Window $button $tip
}
function Update-GameLibraryFilter($w){
    $q=$w.FindName('GameSearch').Text.Trim();$list=$w.FindName('GameList');$matches=@()
    foreach($item in $list.Items){
        $game=Get-DediDeckGame ([string]$item.Tag)
        $show=!$q -or ($game.Name+' '+$game.Genre+' '+$game.Availability).IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -ge 0
        $item.Visibility=if($show){'Visible'}else{'Collapsed'}
        if($show){$matches+=,$item}
    }
    if(!$matches.Count){$list.SelectedIndex=-1}
    elseif(!$list.SelectedItem -or $list.SelectedItem.Visibility -ne 'Visible'){$list.SelectedItem=$matches[0]}
    $w.FindName('GameCount').Text=('{0} of {1} games' -f $matches.Count,$list.Items.Count)
    Update-GameLibraryDetails $w
}
function Refresh-GameLibraryArtwork($w,[string]$id){
    foreach($item in $w.FindName('GameList').Items){if($item.Tag -ceq $id){$item.Content.Children[0].Source=Get-GameLibraryArtwork $id}}
    Update-GameLibraryDetails $w
}
function New-GameLibraryWindow {
    param($Owner,[string]$ActiveGameId='icarus')
    $active=Get-DediDeckGame $ActiveGameId
    if(!$active.CanManage -or $active.Id -cne 'icarus'){throw 'The active game is not supported by this version.'}
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'GameLibraryDialog.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){
        # Reuse the same native brushes as the main shell, including high contrast.
        if($Owner.IsLoaded){$w.Owner=$Owner}
        $w.FontSize=$Owner.FontSize;$w.Icon=$Owner.Icon
        foreach($key in @('AppBg','CardBg','TextBrush','MutedBrush','AccentBrush','GoldBrush','ActiveNav','ButtonBg','HoverBg','BorderBrushSoft','StatusGreen','ScrollTrack','ScrollThumb')){
            $brush=$Owner.Resources[$key]
            if($brush -and ('CompanionThemeResources' -as [type])){[CompanionThemeResources]::SetBrush($w.Resources,$key,$brush.Color.ToString())}
        }
        if('CompanionThemeResources' -as [type]){[CompanionThemeResources]::CopyScrollStyle($Owner.Resources,$w.Resources)}
    }else{$w.WindowStartupLocation='CenterScreen'}
    $w.Width=[Math]::Min($w.Width,[Windows.SystemParameters]::WorkArea.Width)
    $w.Height=[Math]::Min($w.Height,[Windows.SystemParameters]::WorkArea.Height)
    $w.Tag=$active.Id
    $w.FindName('ActiveSummary').Text='Current game: '+$active.Name+'  |  No server changes when browsing'
    $list=$w.FindName('GameList')
    foreach($game in Get-DediDeckGameCatalog){
        $item=New-Object Windows.Controls.ListBoxItem
        $item.Tag=$game.Id
        [Windows.Automation.AutomationProperties]::SetName($item,($game.Name+' - '+$game.Availability))
        $card=New-Object Windows.Controls.StackPanel
        $name=New-GameLibraryText $game.Name 'TextBrush' 19 $true
        $name.Margin=[Windows.Thickness]::new(0,0,0,5)
        [void]$card.Children.Add($name)
        $genre=New-GameLibraryText $game.Genre 'MutedBrush' 12
        [void]$card.Children.Add($genre)
        $status=New-GameLibraryText $(if($game.CanManage){$(if($game.Id -cne 'icarus'){'BETA PREVIEW'}else{'AVAILABLE NOW'})}else{'PLANNED'}) $(if($game.CanManage){'AccentBrush'}else{'GoldBrush'}) 12 $true
        $status.Margin=[Windows.Thickness]::new(0,11,0,0)
        if(($game.Id -cin @('icarus','valheim','windrose','minecraft-java','minecraft-bedrock')) -and (Get-Command Get-DediDeckFleetGameState -ErrorAction SilentlyContinue)){$status.Text+='  |  '+(Get-DediDeckFleetGameState $game.Id)}
        [void]$card.Children.Add($status)
        $tile=New-Object Windows.Controls.DockPanel
        $image=New-Object Windows.Controls.Image;$image.Source=Get-GameLibraryArtwork $game.Id;$image.Width=100;$image.Height=78;$image.Stretch='UniformToFill';$image.Margin=[Windows.Thickness]::new(0,0,10,0)
        [Windows.Controls.DockPanel]::SetDock($image,[Windows.Controls.Dock]::Left)
        [void]$tile.Children.Add($image);[void]$tile.Children.Add($card)
        $item.Content=$tile
        Set-DediDeckContextTip $w $item ($game.Name+' — '+$game.Release+'. Select to see details. Selecting does not start or switch servers.')
        [void]$list.Items.Add($item)
    }
    Initialize-DediDeckWindowPresentation $w
    $list.Add_SelectionChanged({param($sender,$e)$dialog=[Windows.Window]::GetWindow($sender);if($dialog){Update-GameLibraryDetails $dialog}})
    $w.FindName('GameSearch').Add_TextChanged({param($sender,$e)$win=[Windows.Window]::GetWindow($sender);if($win){Update-GameLibraryFilter $win}})
    $w.FindName('ChooseArtwork').Add_Click({
        param($sender,$e)$win=[Windows.Window]::GetWindow($sender);$item=$win.FindName('GameList').SelectedItem
        if(!$item){return}
        try{
            if(!(Show-NativeDialog 'Only use artwork you have permission to display. The selected file will be copied as a local thumbnail, not uploaded or included in a DediDeck release.' $true 'Local artwork' 'Choose file' 'Cancel' -Owner $win)){return}
            $pick=New-Object Microsoft.Win32.OpenFileDialog;$pick.Filter='PNG or JPEG (*.png;*.jpg;*.jpeg)|*.png;*.jpg;*.jpeg';$pick.CheckFileExists=$true
            if($pick.ShowDialog($win)){Set-GameLibraryLocalArtwork ([string]$item.Tag) $pick.FileName;Refresh-GameLibraryArtwork $win ([string]$item.Tag)}
        }catch{[void](Show-NativeDialog $_.Exception.Message $false 'Artwork' -Owner $win)}
    })
    $w.FindName('ResetArtwork').Add_Click({
        param($sender,$e)$win=[Windows.Window]::GetWindow($sender);$item=$win.FindName('GameList').SelectedItem
        if(!$item){return}
        try{
            $id=[string]$item.Tag;$path=Get-GameLibraryArtPath $id;Assert-GameLibraryArtPath $path
            if(Test-Path -LiteralPath $path -PathType Leaf){[IO.File]::Delete($path)}
            if($script:gameLibraryArt){$script:gameLibraryArt.Remove($id)}
            Refresh-GameLibraryArtwork $win $id
        }catch{[void](Show-NativeDialog $_.Exception.Message $false 'Artwork' -Owner $win)}
    })
    $w.FindName('MediaKit').Add_Click({
        param($sender,$e)$win=[Windows.Window]::GetWindow($sender);$item=$win.FindName('GameList').SelectedItem
        if(!$item){return}
        $url=switch -CaseSensitive ([string]$item.Tag){'icarus'{'https://www.rocketwerkz.com/contact/'}'valheim'{'https://valheim.com/press/'}'windrose'{'https://playwindrose.com/'}'minecraft-java'{'https://www.minecraft.net/en-us/download/server'}'minecraft-bedrock'{'https://www.minecraft.net/en-us/download/server/bedrock'}}
        if($url){try{Start-Process $url}catch{[void](Show-NativeDialog 'Unable to open the official media resources.' $false 'Artwork' -Owner $win)}}
    })
    $w.FindName('ResearchToggle').Add_Click({param($sender,$e)Switch-GameResearchView ([Windows.Window]::GetWindow($sender))})
    $w.FindName('ResearchSearch').Add_TextChanged({param($sender,$e)$dialog=[Windows.Window]::GetWindow($sender);if($dialog -and $dialog.FindName('ResearchPanel').Visibility -eq 'Visible'){Update-GameResearchList $dialog}})
    $w.FindName('CloseWindow').Add_Click({param($sender,$e)[Windows.Window]::GetWindow($sender).Close()})
    $w.FindName('ContinueGame').Add_Click({
        param($sender,$e)
        $dialog=[Windows.Window]::GetWindow($sender)
        if($dialog.FindName('ResearchPanel').Visibility -eq 'Visible'){return}
        $item=$dialog.FindName('GameList').SelectedItem
        if(!$item){return}
        $game=Get-DediDeckGame ([string]$item.Tag)
        if($game.CanManage -and $game.Id -cin @('icarus','valheim','windrose','minecraft-java','minecraft-bedrock')){$dialog.Tag=$game.Id;$dialog.Close()}
    })
    foreach($item in $list.Items){if($item.Tag -ceq $active.Id){$list.SelectedItem=$item;break}}
    Update-GameLibraryFilter $w
    $w.Add_Loaded({param($sender,$e)[void]$sender.FindName('GameList').Focus()})
    return $w
}
function Show-GameLibrary {
    $id=if($script:dedideckActiveGame){$script:dedideckActiveGame.GameId}else{'icarus'}
    $dialog=New-GameLibraryWindow -Owner $script:modernWindow -ActiveGameId $id
    [void]$dialog.ShowDialog()
    if($dialog.Tag -ceq 'valheim'){Show-ValheimWorkspace}elseif($dialog.Tag -ceq 'windrose'){Show-WindroseWorkspace}elseif($dialog.Tag -ceq 'minecraft-java'){Show-MinecraftWorkspace}elseif($dialog.Tag -ceq 'minecraft-bedrock'){Show-BedrockWorkspace}
}
