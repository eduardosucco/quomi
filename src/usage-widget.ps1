Add-Type -AssemblyName PresentationFramework, System.Windows.Forms, System.Drawing
. "$PSScriptRoot\common.ps1"
$theme = Get-Theme
$transparency = Get-Transparency

$accounts = @(
    Get-ConnectedAccounts | ForEach-Object {
        $_ | Add-Member -PassThru -NotePropertyMembers @{
            key   = "$($_.provider)_$($_.name -replace '-', '_')"
            title = "$($Providers[$_.provider].Label) · $($_.label)"
        }
    }
)
$accounts | Where-Object provider -eq 'claude' | ForEach-Object { Remove-ClaudeStatusline $_ }

$intervalFile = "$PSScriptRoot\interval.txt"
$minMinutes = 5
$savedMinutes = 0
if (Test-Path $intervalFile) { [void][int]::TryParse((Get-Content $intervalFile -Raw).Trim(), [ref]$savedMinutes) }
$pollSeconds = 60 * [Math]::Max($savedMinutes, $minMinutes)
$maxBackoffSeconds = 900
$sizeFile = "$PSScriptRoot\size.txt"
$invariant = [cultureinfo]::InvariantCulture

$sections = foreach ($account in $accounts) {
    $title = [Security.SecurityElement]::Escape($account.title)
    "<StackPanel Orientation=`"Horizontal`" Margin=`"0,2,0,0`"><Viewbox x:Name=`"logo_$($account.key)`" Width=`"12`" Height=`"12`" Margin=`"0,0,6,0`" VerticalAlignment=`"Center`" Visibility=`"Collapsed`"/><TextBlock x:Name=`"name_$($account.key)`" Text=`"$title`" FontWeight=`"SemiBold`"/></StackPanel>"
    "<StackPanel x:Name=`"rows_$($account.key)`"><TextBlock Text=`"Carregando...`"/></StackPanel>"
    "<TextBlock x:Name=`"status_$($account.key)`" MaxWidth=`"168`" TextWrapping=`"Wrap`" Visibility=`"Collapsed`"/>"
}
if (-not $accounts) {
    $sections = '<TextBlock x:Name="empty" Text="Nenhuma conta: botão direito &gt; Gerenciar contas"/>'
}

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Quomi" SizeToContent="WidthAndHeight" WindowStyle="None" FontSize="11"
        AllowsTransparency="True" Background="Transparent" Topmost="True" ShowInTaskbar="False">
  <Border x:Name="frame" BorderThickness="1" CornerRadius="8" Padding="10,6">
    <StackPanel>
      $($sections -join "`n")
    </StackPanel>
  </Border>
</Window>
"@

$window = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
function Get-Control($name) { $window.FindName($name) }

function New-Brush($hex, $transparency = 0) {
    $color = [Windows.Media.ColorConverter]::ConvertFromString($hex)
    $alpha = [byte][Math]::Round(255 * (1 - $transparency / 100))
    [Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromArgb($alpha, $color.R, $color.G, $color.B))
}

function Set-Background($solid) {
    $level = if ($solid) { 0 } else { $transparency }
    $frame = Get-Control 'frame'
    $frame.Background = New-Brush $theme.Bg $level
    $frame.BorderBrush = New-Brush $theme.Line $level
}

function Update-Appearance {
    $script:theme = Get-Theme
    $script:transparency = Get-Transparency
    Set-Background $window.IsMouseOver
    $empty = Get-Control 'empty'
    if ($empty) { $empty.Foreground = New-Brush $theme.Text }
    foreach ($account in $accounts) {
        (Get-Control "name_$($account.key)").Foreground = New-Brush $theme.Brand
        (Get-Control "status_$($account.key)").Foreground = New-Brush $theme.High
        Set-Logo $account
        $state = $states[$account.key]
        if ($state.Limits) { Update-Rows $account $state.Limits; continue }
        foreach ($child in (Get-Control "rows_$($account.key)").Children) { $child.Foreground = New-Brush $theme.Muted }
    }
    foreach ($item in $themeMenu.DropDownItems) { if ($item.Tag) { $item.Checked = $item.Tag -eq (Get-ThemeName) } }
    foreach ($item in $transparencyMenu.DropDownItems) { $item.Checked = $item.Tag -eq $transparency }
}

function Set-Logo($account) {
    $svg = Get-ProviderLogo $account.provider
    if ($svg -notmatch ' d="([^"]+)"') { return }
    $data = $Matches[1]
    $fill = if ($svg -match 'fill="(#[0-9A-Fa-f]{6})"') { $Matches[1] } else { $theme.Text }
    try { $geometry = [Windows.Media.Geometry]::Parse($data) } catch { return }
    $logo = Get-Control "logo_$($account.key)"
    $logo.Child = [Windows.Shapes.Path]@{ Data = $geometry; Fill = New-Brush $fill }
    $logo.Visibility = 'Visible'
}

$states = @{}
foreach ($account in $accounts) {
    $states[$account.key] = @{ Job = $null; NextPoll = [datetime]::MinValue; Wait = $pollSeconds; Resets = @(); Limits = $null }
}

function Set-Status($account, $text) {
    $label = Get-Control "status_$($account.key)"
    $label.Text = $text
    $label.Visibility = if ($text) { 'Visible' } else { 'Collapsed' }
}

function Start-Request($account) {
    $states[$account.key].Job = Start-ThreadJob -ArgumentList $PSScriptRoot, $account {
        param($root, $account)
        $ErrorActionPreference = 'Stop'
        . "$root\common.ps1"
        & "Get-$($account.provider)Usage" $account
    }
}

function Complete-Request($account) {
    $state = $states[$account.key]
    $job = $state.Job
    $state.Job = $null
    try {
        Update-Rows $account @(Receive-Job $job -ErrorAction Stop)
        $state.Wait = $pollSeconds
        (Get-Control "name_$($account.key)").ToolTip = "Atualizado às $(Get-Date -Format 'HH:mm')"
        Set-Status $account ''
    } catch {
        $state.Wait = [Math]::Min($state.Wait * 2, [Math]::Max($maxBackoffSeconds, $pollSeconds))
        $panel = Get-Control "rows_$($account.key)"
        if ($panel.Children.Count -and $panel.Children[0] -is [Windows.Controls.TextBlock]) { $panel.Children.Clear() }
        Set-Status $account $_.Exception.Message
    } finally {
        Remove-Job $job -Force
        $state.NextPoll = (Get-Date).AddSeconds($state.Wait)
    }
}

function New-Row($limit) {
    [xml]$row = @"
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">
  <Grid.ColumnDefinitions>
    <ColumnDefinition Width="Auto" MinWidth="22"/><ColumnDefinition Width="70"/>
    <ColumnDefinition Width="36"/><ColumnDefinition Width="42"/>
  </Grid.ColumnDefinitions>
  <TextBlock x:Name="label" Foreground="$($theme.Muted)" MaxWidth="80" TextTrimming="CharacterEllipsis" Margin="0,0,4,0"/>
  <Border Grid.Column="1" Width="64" Height="6" CornerRadius="3" Background="$($theme.Track)" HorizontalAlignment="Left" VerticalAlignment="Center">
    <Border x:Name="bar" CornerRadius="3" HorizontalAlignment="Left"/>
  </Border>
  <TextBlock x:Name="percent" Grid.Column="2" Foreground="$($theme.Text)" TextAlignment="Right"/>
  <TextBlock x:Name="reset" Grid.Column="3" Foreground="$($theme.Muted)" TextAlignment="Right"/>
</Grid>
"@
    $grid = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($row))
    $percent = [Math]::Round($limit.Percent)
    $grid.FindName('label').Text = $limit.Label
    $grid.FindName('percent').Text = "$percent%"
    $bar = $grid.FindName('bar')
    $bar.Width = 0.64 * [Math]::Min([Math]::Max($percent, 0), 100)
    $color = if ($percent -ge 80) { $theme.High } elseif ($percent -ge 50) { $theme.Mid } else { $theme.Low }
    $bar.Background = New-Brush $color
    $grid
}

function Update-Rows($account, $limits) {
    $panel = Get-Control "rows_$($account.key)"
    $panel.Children.Clear()
    $states[$account.key].Limits = $limits
    $states[$account.key].Resets = @(
        foreach ($limit in $limits) {
            $row = New-Row $limit
            [void]$panel.Children.Add($row)
            @{ Label = $row.FindName('reset'); At = $limit.ResetsAt }
        }
    )
    Update-Countdown $account
}

function Update-Countdown($account) {
    foreach ($reset in $states[$account.key].Resets) {
        if ($null -eq $reset.At) { $reset.Label.Text = '—'; continue }
        $left = $reset.At - [DateTimeOffset]::Now
        $reset.Label.Text = if ($left.TotalSeconds -le 0) { '...' }
            elseif ($left.TotalDays -ge 1) { "$($left.Days)d$($left.Hours)h" }
            else { '{0}h{1:00}' -f $left.Hours, $left.Minutes }
    }
}

function Switch-Visibility {
    if ($window.IsVisible) { $window.Hide() } else { $window.Show() }
}

function Set-Scale($value) {
    $script:scale = [Math]::Round([Math]::Min([Math]::Max($value, 0.8), 2.5), 2)
    $window.Content.LayoutTransform = [Windows.Media.ScaleTransform]::new($script:scale, $script:scale)
    Set-Content $sizeFile $script:scale.ToString($invariant)
}

function Uninstall-Quomi {
    $question = 'Remover o Quomi deste computador? Suas contas continuam conectadas.'
    if ([System.Windows.Forms.MessageBox]::Show($question, 'Quomi', 'YesNo', 'Question') -ne 'Yes') { return }
    $uninstaller = "$PSScriptRoot\uninstall.exe"
    if (Test-Path $uninstaller) {
        Start-Process $uninstaller '/S'
        $window.Close()
        return
    }
    Set-Startup $false
    Get-ClaudeAccounts | ForEach-Object { Remove-ClaudeStatusline $_ }
    Remove-Item (Get-ShortcutPath 'Desktop') -ErrorAction SilentlyContinue
    $script:uninstall = $true
    $window.Close()
}

$menu = [System.Windows.Forms.ContextMenuStrip]::new()
$menu.Items.Add('Mostrar/ocultar').Add_Click({ Switch-Visibility })

$sizeMenu = [System.Windows.Forms.ToolStripMenuItem]::new('Tamanho')
$sizes = [ordered]@{ 'Pequeno' = 1.0; 'Médio' = 1.3; 'Grande' = 1.6; 'Enorme' = 2.0 }
foreach ($size in $sizes.GetEnumerator()) {
    $item = $sizeMenu.DropDownItems.Add($size.Key)
    $item.Tag = $size.Value
    $item.Add_Click({ param($clicked) Set-Scale $clicked.Tag })
}
[void]$menu.Items.Add($sizeMenu)

$themeMenu = [System.Windows.Forms.ToolStripMenuItem]::new('Tema')
foreach ($name in $Themes.Keys) {
    if ($name -eq 'Solarized Light') { [void]$themeMenu.DropDownItems.Add('-') }
    $item = $themeMenu.DropDownItems.Add($name)
    $item.Tag = $name
    $item.Add_Click({ param($clicked) Set-Theme $clicked.Tag; Update-Appearance })
}
[void]$themeMenu.DropDownItems.Add('-')
$themeMenu.DropDownItems.Add('Ver prévias...').Add_Click({ Start-AccountManager })
[void]$menu.Items.Add($themeMenu)

$transparencyMenu = [System.Windows.Forms.ToolStripMenuItem]::new('Transparência')
foreach ($level in $TransparencyLevels) {
    $item = $transparencyMenu.DropDownItems.Add("$level%")
    $item.Tag = $level
    $item.Add_Click({ param($clicked) Set-Transparency $clicked.Tag; Update-Appearance })
}
[void]$menu.Items.Add($transparencyMenu)

$pin = [System.Windows.Forms.ToolStripMenuItem]::new('Sempre visível')
$pin.CheckOnClick = $true
$pin.Checked = $true
$pin.Add_CheckedChanged({ $window.Topmost = $pin.Checked })

$startup = [System.Windows.Forms.ToolStripMenuItem]::new('Iniciar com o Windows')
$startup.CheckOnClick = $true
$startup.Checked = Test-Path (Get-ShortcutPath 'Startup')
$startup.Add_CheckedChanged({ Set-Startup $startup.Checked })

$settings = [System.Windows.Forms.ToolStripMenuItem]::new('Configurações')
[void]$settings.DropDownItems.Add($pin)
[void]$settings.DropDownItems.Add($startup)

[void]$menu.Items.Add($settings)

function Update-IntervalMenu {
    $minutes = $pollSeconds / 60
    $preset = $false
    foreach ($item in $intervalMenu.DropDownItems) {
        if ($item.Tag -is [int]) { $item.Checked = $item.Tag -eq $minutes; $preset = $preset -or $item.Checked }
    }
    $custom.Checked = -not $preset
    $custom.Text = if ($preset) { 'Personalizado...' } else { "Personalizado ($minutes min)..." }
}

function Set-PollInterval($minutes) {
    $script:pollSeconds = 60 * [Math]::Max([int]$minutes, $minMinutes)
    Set-Content $intervalFile ($pollSeconds / 60)
    foreach ($state in $states.Values) {
        $state.Wait = $pollSeconds
        $state.NextPoll = (Get-Date).AddSeconds($pollSeconds)
    }
    Update-IntervalMenu
}

function Show-IntervalDialog {
    $form = [System.Windows.Forms.Form]@{
        Text = 'Quomi'; FormBorderStyle = 'FixedDialog'; StartPosition = 'CenterScreen'; TopMost = $true
        MaximizeBox = $false; MinimizeBox = $false; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'; Padding = 12
    }
    $layout = [System.Windows.Forms.FlowLayoutPanel]@{ FlowDirection = 'TopDown'; AutoSize = $true }
    $label = [System.Windows.Forms.Label]@{ Text = "Atualizar a cada quantos minutos? (mínimo $minMinutes)"; AutoSize = $true }
    $field = [System.Windows.Forms.NumericUpDown]@{ Minimum = $minMinutes; Maximum = 1440; Value = $pollSeconds / 60 }
    $ok = [System.Windows.Forms.Button]@{ Text = 'OK'; DialogResult = 'OK' }
    $layout.Controls.AddRange(@($label, $field, $ok))
    $form.Controls.Add($layout)
    $form.AcceptButton = $ok
    if ($form.ShowDialog() -eq 'OK') { Set-PollInterval $field.Value }
    $form.Dispose()
}

$intervalMenu = [System.Windows.Forms.ToolStripMenuItem]::new('Atualização')
$intervalMenu.DropDownItems.Add('Atualizar agora').Add_Click({ foreach ($state in $states.Values) { $state.NextPoll = [datetime]::MinValue } })
[void]$intervalMenu.DropDownItems.Add('-')
foreach ($minutes in 5, 10, 15, 30, 60) {
    $item = $intervalMenu.DropDownItems.Add($(if ($minutes -lt 60) { "A cada $minutes min" } else { 'A cada 1 h' }))
    $item.Tag = $minutes
    $item.Add_Click({ param($clicked) Set-PollInterval $clicked.Tag })
}
$custom = $intervalMenu.DropDownItems.Add('Personalizado...')
$custom.Add_Click({ Show-IntervalDialog })
Update-IntervalMenu
[void]$menu.Items.Add($intervalMenu)
$menu.Items.Add('Gerenciar contas').Add_Click({ Start-AccountManager })
$menu.Items.Add('Sair').Add_Click({ $window.Close() })
[void]$menu.Items.Add('-')
$menu.Items.Add('Desinstalar').Add_Click({ Uninstall-Quomi })

$tray = [System.Windows.Forms.NotifyIcon]::new()
$tray.Icon = [System.Drawing.Icon]::new("$PSScriptRoot\quomi.ico", 16, 16)
$tray.Text = 'Quomi'
$tray.ContextMenuStrip = $menu
$tray.Add_MouseClick({
    param($source, $click)
    if ($click.Button -eq 'Left') { Switch-Visibility }
})
$tray.Visible = $true

$window.Add_MouseLeftButtonDown({
    param($source, $click)
    if ($click.ClickCount -eq 2) { $window.Hide() } else { $window.DragMove() }
})
$window.Add_MouseRightButtonUp({ $menu.Show([System.Windows.Forms.Cursor]::Position) })
$window.Add_MouseEnter({ Set-Background $true })
$window.Add_MouseLeave({ Set-Background $false })
$window.Add_PreviewMouseWheel({
    param($source, $wheel)
    if ([System.Windows.Forms.Control]::ModifierKeys -band [System.Windows.Forms.Keys]::Control) {
        $step = if ($wheel.Delta -gt 0) { 0.1 } else { -0.1 }
        Set-Scale ($script:scale + $step)
    }
})
$window.Add_SizeChanged({
    param($source, $change)
    if ($change.PreviousSize.Height -eq 0) { return }
    $window.Left -= $change.NewSize.Width - $change.PreviousSize.Width
    $window.Top -= $change.NewSize.Height - $change.PreviousSize.Height
})
$window.Add_Closed({ [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() })

$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromSeconds(1)
$reloadFile = "$PSScriptRoot\reload"
$appearanceFile = "$PSScriptRoot\appearance"
Remove-Item $reloadFile, $appearanceFile -ErrorAction SilentlyContinue
$timer.Add_Tick({
    if (Test-Path $appearanceFile) {
        Remove-Item $appearanceFile -ErrorAction SilentlyContinue
        Update-Appearance
    }
    if (Test-Path $reloadFile) {
        Remove-Item $reloadFile -ErrorAction SilentlyContinue
        $script:reload = $true
        $window.Close()
        return
    }
    foreach ($account in $accounts) {
        $state = $states[$account.key]
        if ($state.Job) {
            if ($state.Job.State -notin 'NotStarted', 'Running') { Complete-Request $account }
        } elseif ((Get-Date) -ge $state.NextPoll) {
            Start-Request $account
        }
        Update-Countdown $account
    }
})

Update-Appearance
$saved = if (Test-Path $sizeFile) { [double]::Parse((Get-Content $sizeFile), $invariant) } else { 1.0 }
Set-Scale $saved
$window.Show()
$window.UpdateLayout()
$area = [Windows.SystemParameters]::WorkArea
$window.Left = $area.Right - $window.ActualWidth - 12
$window.Top = $area.Bottom - $window.ActualHeight - 12

$timer.Start()
[Windows.Threading.Dispatcher]::Run()
$timer.Stop()
$tray.Dispose()
Get-Job | Remove-Job -Force
if ($reload) { Start-Widget }
if ($uninstall -and $PSScriptRoot -eq "$env:LOCALAPPDATA\Quomi") {
    Set-Location $env:TEMP
    Remove-Item $PSScriptRoot -Recurse -Force
}
