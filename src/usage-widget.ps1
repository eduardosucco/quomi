Add-Type -AssemblyName PresentationFramework, System.Windows.Forms, System.Drawing
. "$PSScriptRoot\common.ps1"

$accounts = @(
    Get-ConnectedAccounts | ForEach-Object {
        $_ | Add-Member -PassThru -NotePropertyMembers @{
            key    = "$($_.provider)_$($_.name -replace '-', '_')"
            title  = "$($Providers[$_.provider].Label) · $($_.label)"
            limits = $Providers[$_.provider].Limits
        }
    }
)
$pollSeconds = 180
$maxBackoffSeconds = 900
$sizeFile = "$PSScriptRoot\size.txt"
$invariant = [cultureinfo]::InvariantCulture

function New-RowXaml($account, $limit) {
    $id = "$($account.key)_$limit"
    @"
<Grid>
  <Grid.ColumnDefinitions>
    <ColumnDefinition Width="20"/><ColumnDefinition Width="70"/>
    <ColumnDefinition Width="36"/><ColumnDefinition Width="42"/>
  </Grid.ColumnDefinitions>
  <TextBlock Text="$limit" Foreground="#8F8996"/>
  <Border Grid.Column="1" Width="64" Height="6" CornerRadius="3" Background="#2A2730" HorizontalAlignment="Left" VerticalAlignment="Center">
    <Border x:Name="bar_$id" Width="0" CornerRadius="3" HorizontalAlignment="Left"/>
  </Border>
  <TextBlock x:Name="percent_$id" Grid.Column="2" Text="--" Foreground="White" TextAlignment="Right"/>
  <TextBlock x:Name="reset_$id" Grid.Column="3" Foreground="#8F8996" TextAlignment="Right"/>
</Grid>
"@
}

$sections = foreach ($account in $accounts) {
    $title = [Security.SecurityElement]::Escape($account.title)
    "<TextBlock x:Name=`"name_$($account.key)`" Text=`"$title`" Foreground=`"#FF6A00`" FontWeight=`"SemiBold`" Margin=`"0,2,0,0`"/>"
    foreach ($limit in $account.limits) { New-RowXaml $account $limit }
    "<TextBlock x:Name=`"status_$($account.key)`" Foreground=`"#E5A0A0`" MaxWidth=`"168`" TextWrapping=`"Wrap`" Visibility=`"Collapsed`"/>"
}
if (-not $accounts) {
    $sections = '<TextBlock Text="Nenhuma conta: botão direito &gt; Gerenciar contas" Foreground="White"/>'
}

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Quomi" SizeToContent="WidthAndHeight" WindowStyle="None" FontSize="11"
        AllowsTransparency="True" Background="Transparent" Topmost="True" ShowInTaskbar="False" Opacity="0.75">
  <Border Background="#E60D0F12" CornerRadius="8" Padding="10,6">
    <StackPanel>
      $($sections -join "`n")
    </StackPanel>
  </Border>
</Window>
"@

$window = [Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
function Get-Control($name) { $window.FindName($name) }

$client = [System.Net.Http.HttpClient]::new()
$client.Timeout = [TimeSpan]::FromSeconds(10)
$states = @{}
foreach ($account in $accounts) {
    $states[$account.key] = @{ Task = $null; NextPoll = [datetime]::MinValue; Backoff = $pollSeconds; Resets = @{} }
}

function Set-Status($account, $text) {
    $label = Get-Control "status_$($account.key)"
    $label.Text = $text
    $label.Visibility = if ($text) { 'Visible' } else { 'Collapsed' }
}

function Start-Request($account) {
    $state = $states[$account.key]
    $state.NextPoll = (Get-Date).AddSeconds($pollSeconds)
    try {
        $state.Task = $client.SendAsync((& "New-$($account.provider)UsageRequest" $account))
    } catch {
        Set-Status $account 'Sem login nesta conta'
    }
}

function Complete-Request($account) {
    $state = $states[$account.key]
    $task = $state.Task
    $state.Task = $null
    try {
        $response = $task.GetAwaiter().GetResult()
        $code = [int]$response.StatusCode
        if ($code -eq 429) {
            $state.Backoff = [Math]::Min($state.Backoff * 2, $maxBackoffSeconds)
            $wait = [Math]::Max($state.Backoff, [int]$response.Headers.RetryAfter.Delta.TotalSeconds)
            $state.NextPoll = (Get-Date).AddSeconds($wait)
            Set-Status $account "Aguardando até $($state.NextPoll.ToString('HH:mm'))"
            return
        }
        if ($code -eq 401) {
            Set-Status $account 'Sessão expirada: abra a ferramenta desta conta'
            return
        }
        if (-not $response.IsSuccessStatusCode) { throw "HTTP $code" }
        $json = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
        $usage = & "ConvertFrom-$($account.provider)Usage" $json
        $state.Backoff = $pollSeconds
        foreach ($limit in $account.limits) { Update-Row $account $limit $usage[$limit] }
        (Get-Control "name_$($account.key)").ToolTip = "Atualizado às $(Get-Date -Format 'HH:mm')"
        Set-Status $account ''
    } catch {
        Set-Status $account "Falha: $($_.Exception.Message)"
    }
}

function Update-Row($account, $limit, $data) {
    if ($null -eq $data) { return }
    $id = "$($account.key)_$limit"
    $percent = [Math]::Round($data.Percent)
    (Get-Control "percent_$id").Text = "$percent%"
    $bar = Get-Control "bar_$id"
    $bar.Width = 0.64 * [Math]::Min($percent, 100)
    $color = if ($percent -ge 80) { '#E5484D' } elseif ($percent -ge 50) { '#FF7A59' } else { '#D9F08C' }
    $bar.Background = [Windows.Media.BrushConverter]::new().ConvertFromString($color)
    $states[$account.key].Resets[$limit] = $data.ResetsAt
    Update-Countdown $account $limit
}

function Update-Countdown($account, $limit) {
    $resets = $states[$account.key].Resets
    if (-not $resets.ContainsKey($limit)) { return }
    $label = Get-Control "reset_$($account.key)_$limit"
    if ($null -eq $resets[$limit]) {
        $label.Text = '—'
        return
    }
    $left = $resets[$limit] - [DateTimeOffset]::Now
    $label.Text = if ($left.TotalSeconds -le 0) { '...' }
        elseif ($left.TotalDays -ge 1) { "$($left.Days)d$($left.Hours)h" }
        else { '{0}h{1:00}' -f $left.Hours, $left.Minutes }
}

function Switch-Visibility {
    if ($window.IsVisible) { $window.Hide() } else { $window.Show() }
}

function Set-Scale($value) {
    $script:scale = [Math]::Round([Math]::Min([Math]::Max($value, 0.8), 2.5), 2)
    $right = $window.Left + $window.ActualWidth
    $bottom = $window.Top + $window.ActualHeight
    $window.Content.LayoutTransform = [Windows.Media.ScaleTransform]::new($script:scale, $script:scale)
    if ($window.IsVisible) {
        $window.UpdateLayout()
        $window.Left = $right - $window.ActualWidth
        $window.Top = $bottom - $window.ActualHeight
    }
    Set-Content $sizeFile $script:scale.ToString($invariant)
}

function Uninstall-Quomi {
    $question = 'Remover o Quomi deste computador? Suas contas continuam conectadas.'
    if ([System.Windows.Forms.MessageBox]::Show($question, 'Quomi', 'YesNo', 'Question') -ne 'Yes') { return }
    Set-Startup $false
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

$menu.Items.Add('Atualizar agora').Add_Click({ foreach ($state in $states.Values) { $state.NextPoll = [datetime]::MinValue } })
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
$window.Add_MouseEnter({ $window.Opacity = 1 })
$window.Add_MouseLeave({ $window.Opacity = 0.75 })
$window.Add_PreviewMouseWheel({
    param($source, $wheel)
    if ([System.Windows.Forms.Control]::ModifierKeys -band [System.Windows.Forms.Keys]::Control) {
        $step = if ($wheel.Delta -gt 0) { 0.1 } else { -0.1 }
        Set-Scale ($script:scale + $step)
    }
})
$window.Add_Closed({ [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() })

$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromSeconds(1)
$timer.Add_Tick({
    foreach ($account in $accounts) {
        $state = $states[$account.key]
        if ($state.Task) {
            if ($state.Task.IsCompleted) { Complete-Request $account }
        } elseif ((Get-Date) -ge $state.NextPoll) {
            Start-Request $account
        }
        foreach ($limit in $account.limits) { Update-Countdown $account $limit }
    }
})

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
$client.Dispose()
if ($uninstall -and $PSScriptRoot -eq "$env:LOCALAPPDATA\Quomi") {
    Set-Location $env:TEMP
    Remove-Item $PSScriptRoot -Recurse -Force
}
