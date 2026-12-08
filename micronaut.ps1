#Requires -Version 7
# micronaut-ui.ps1 — WPF Chat UI for MX-2 Shard AI
# Launch: pwsh -STA -File .\micronaut-ui.ps1

param(
    [string]$CliPath = "C:\Users\canna\.micronauts\models\micronauts\native\micronaut.exe"
)

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# ── XAML ──────────────────────────────────────────────────────────────────────
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="MX-2 Shard AI — Micronaut Terminal"
        Height="760" Width="1140" MinWidth="700" MinHeight="460"
        WindowStartupLocation="CenterScreen"
        Background="#0D1117" FontFamily="Consolas">
  <Grid>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="2.5*" MinWidth="420"/>
      <ColumnDefinition Width="5"/>
      <ColumnDefinition Width="1*"   MinWidth="220"/>
    </Grid.ColumnDefinitions>

    <!-- ═══ LEFT: Chat panel ═══ -->
    <Grid Grid.Column="0">
      <Grid.RowDefinitions>
        <RowDefinition Height="42"/>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="60"/>
      </Grid.RowDefinitions>

      <!-- Header -->
      <Border Background="#161B22" BorderBrush="#21262D" BorderThickness="0,0,0,1">
        <DockPanel Margin="14,0">
          <Ellipse x:Name="StatusDot" Width="9" Height="9" Fill="#3FB950"
                   VerticalAlignment="Center" Margin="0,0,9,0"/>
          <TextBlock Text="MX-2 Shard AI" Foreground="#E6EDF3"
                     FontSize="13" FontWeight="Bold" VerticalAlignment="Center"/>
          <TextBlock x:Name="StatusLabel" Text="  ready"
                     Foreground="#8B949E" FontSize="11" VerticalAlignment="Center"/>
        </DockPanel>
      </Border>

      <!-- Chat feed -->
      <ScrollViewer Grid.Row="1" x:Name="FeedScroll"
                    VerticalScrollBarVisibility="Auto" Background="#0D1117">
        <StackPanel x:Name="Feed" Margin="14,8,14,8"/>
      </ScrollViewer>

      <!-- Options panel (multi-select, hidden by default) -->
      <Border Grid.Row="2" x:Name="OptionsPanel" Visibility="Collapsed"
              Background="#161B22" BorderBrush="#30363D" BorderThickness="0,1,0,0"
              Padding="14,10">
        <WrapPanel x:Name="OptionsWrap"/>
      </Border>

      <!-- Input bar -->
      <Border Grid.Row="3" Background="#161B22" BorderBrush="#21262D" BorderThickness="0,1,0,0">
        <Grid Margin="10,10">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <TextBox x:Name="InputBox"
                   Background="#0D1117" Foreground="#E6EDF3" CaretBrush="#58A6FF"
                   BorderBrush="#30363D" BorderThickness="1"
                   FontSize="13" Padding="10,6" Height="38" VerticalContentAlignment="Center"
                   ToolTip="Type a message — Enter or Send"/>
          <Button x:Name="SendBtn" Grid.Column="1" Content="  Send  "
                  Background="#238636" Foreground="White" BorderThickness="0"
                  FontSize="13" FontWeight="SemiBold" Height="38"
                  Margin="8,0,0,0" Cursor="Hand"/>
        </Grid>
      </Border>
    </Grid>

    <!-- Splitter -->
    <GridSplitter Grid.Column="1" Width="5" Background="#21262D" HorizontalAlignment="Stretch"/>

    <!-- ═══ RIGHT: Todo + Model Manager ═══ -->
    <Grid Grid.Column="2" Background="#0D1117">
      <Grid.RowDefinitions>
        <RowDefinition Height="42"/>
        <RowDefinition Height="*" MinHeight="60"/>
        <RowDefinition Height="42"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>

      <!-- TODO header -->
      <Border Background="#161B22" BorderBrush="#21262D" BorderThickness="0,0,0,1">
        <TextBlock Text="📋  TODO" Foreground="#E6EDF3" FontSize="12" FontWeight="Bold"
                   VerticalAlignment="Center" Margin="14,0"/>
      </Border>
      <!-- TODO list -->
      <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" Padding="0">
        <StackPanel x:Name="TodoPanel" Margin="8,8,8,8"/>
      </ScrollViewer>

      <!-- MODELS header -->
      <Border Grid.Row="2" Background="#161B22" BorderBrush="#21262D" BorderThickness="0,1,0,1">
        <DockPanel Margin="10,0">
          <TextBlock Text="🧠  MODELS" Foreground="#E6EDF3" FontSize="12" FontWeight="Bold"
                     VerticalAlignment="Center"/>
          <Button x:Name="RefreshModelsBtn" Content="⟳" DockPanel.Dock="Right"
                  HorizontalAlignment="Right" Background="#161B22" Foreground="#58A6FF"
                  BorderThickness="0" FontSize="13" Padding="6,1" Cursor="Hand"
                  VerticalAlignment="Center" ToolTip="Refresh models"/>
          <Button x:Name="LmStudioBtn" Content="LM Studio  ●OFF"
                  DockPanel.Dock="Right" HorizontalAlignment="Right"
                  Background="#21262D" Foreground="#8B949E"
                  BorderBrush="#30363D" BorderThickness="1"
                  FontSize="10" Padding="7,3" Cursor="Hand"
                  VerticalAlignment="Center"/>
        </DockPanel>
      </Border>
      <!-- MODEL list -->
      <Border Grid.Row="3" BorderBrush="#21262D" BorderThickness="0,0,0,1" MaxHeight="200">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel x:Name="ModelPanel" Margin="6,4,6,6"/>
        </ScrollViewer>
      </Border>
    </Grid>
  </Grid>
</Window>
"@

# ── Build window ───────────────────────────────────────────────────────────────
$reader = [System.Xml.XmlNodeReader]::new($xaml)
$window    = [System.Windows.Markup.XamlReader]::Load($reader)
$feed      = $window.FindName('Feed')
$scroll    = $window.FindName('FeedScroll')
$inputBox  = $window.FindName('InputBox')
$sendBtn   = $window.FindName('SendBtn')
$statusLbl = $window.FindName('StatusLabel')
$statusDot = $window.FindName('StatusDot')
$optPanel  = $window.FindName('OptionsPanel')
$optWrap   = $window.FindName('OptionsWrap')
$todoPanel        = $window.FindName('TodoPanel')
$lmStudioBtn      = $window.FindName('LmStudioBtn')
$modelPanel       = $window.FindName('ModelPanel')
$refreshModelsBtn = $window.FindName('RefreshModelsBtn')

# ── Status helpers ─────────────────────────────────────────────────────────────
function Set-Status([string]$text, [string]$color = '#8B949E') {
    $statusLbl.Text = "  $text"
    $statusDot.Fill = [System.Windows.Media.SolidColorBrush]::new(
        [System.Windows.Media.ColorConverter]::ConvertFromString($color)
    )
}
function Set-Busy  { Set-Status 'thinking...' '#F0883E' }
function Set-Ready { Set-Status 'ready'        '#3FB950' }

# ── Model manager state ────────────────────────────────────────────────────────
$script:LmStudioEnabled  = $true
$script:ActiveModel      = $null   # null = auto-detect from LM Studio /v1/models
$script:LmStudioModels   = @()     # cached from /api/v1/models
$script:ShardsHome       = if ($env:SHARDS_HOME) { $env:SHARDS_HOME } `
                           else { Join-Path $HOME '.shards' }

# SW-1 swarm port map: label -> port
$script:SwarmPorts = [ordered]@{
    'PM-1'  = 8000
    'BR-1'  = 3172
    'VM-1'  = 3173
    'OV-1'  = 3174
    'KX-1'  = 3175
    'FG-1'  = 3176
    'DX-1'  = 3177
}

function Test-TcpPort([int]$port) {
    try {
        $tcp = [System.Net.Sockets.TcpClient]::new()
        $ar  = $tcp.BeginConnect('127.0.0.1', $port, $null, $null)
        $ok  = $ar.AsyncWaitHandle.WaitOne(300, $false)
        if ($ok -and $tcp.Connected) { $tcp.Close(); return $true }
        $tcp.Close(); return $false
    } catch { return $false }
}

function Fetch-LmStudioModels {
    $script:LmStudioModels = @()
    try {
        $base = if ($env:LM_STUDIO_URL) { $env:LM_STUDIO_URL } else { 'http://localhost:1234' }
        $resp = Invoke-RestMethod -Uri "$base/api/v1/models" -Method Get `
                    -TimeoutSec 3 -ErrorAction Stop
        foreach ($m in $resp.models) {
            $instances = $m.loaded_instances
            if ($instances -and $instances.Count -gt 0) {
                foreach ($inst in $instances) {
                    $script:LmStudioModels += [PSCustomObject]@{
                        Id     = $inst.id
                        Key    = $m.key
                        Loaded = $true
                    }
                }
            } else {
                $script:LmStudioModels += [PSCustomObject]@{
                    Id     = $m.key
                    Key    = $m.key
                    Loaded = $false
                }
            }
        }
    } catch {
        # LM Studio not running — silent
    }
}

function Update-LmBtn {
    if ($script:LmStudioEnabled) {
        $lmStudioBtn.Content    = "LM Studio  ●ON"
        $lmStudioBtn.Foreground = [System.Windows.Media.SolidColorBrush]::new(
            [System.Windows.Media.ColorConverter]::ConvertFromString('#3FB950'))
    } else {
        $lmStudioBtn.Content    = "LM Studio  ●OFF"
        $lmStudioBtn.Foreground = [System.Windows.Media.SolidColorBrush]::new(
            [System.Windows.Media.ColorConverter]::ConvertFromString('#8B949E'))
    }
}

function Populate-Models {
    $modelPanel.Children.Clear()
    $shardsDir    = $PSScriptRoot
    $modelsDir    = Join-Path $shardsDir 'models'
    $superDir     = Join-Path $shardsDir 'supernaut'

    # ── Section header helper ──────────────────────────────────────────────────
    function Add-SectionHeader([string]$title) {
        $hdr = [System.Windows.Controls.TextBlock]::new()
        $hdr.Text      = $title
        $hdr.FontSize  = 8
        $hdr.Foreground = [System.Windows.Media.SolidColorBrush]::new(
            [System.Windows.Media.ColorConverter]::ConvertFromString('#484F58'))
        $hdr.Margin    = [System.Windows.Thickness]::new(8, 6, 4, 2)
        $modelPanel.Children.Add($hdr) | Out-Null
    }

    # backend label helper
    function Get-BackendLabel([string]$name) {
        if ($name -match '\.s7$')   { return '🧠' }
        if ($name -match '\.gguf$') { return '⚡' }
        if ($name -match 'validator|verif') { return '✅' }
        if ($name -match '\.zst$')  { return '📦' }
        if ($name -match '\.bin$')  { return '💾' }
        return '  '
    }

    function Add-ModelRow([string]$displayName, [string]$selectKey, [bool]$loaded = $false, [string]$badge = '') {
        $isActive = ($script:ActiveModel -eq $selectKey)
        $row = [System.Windows.Controls.Border]::new()
        $row.CornerRadius = [System.Windows.CornerRadius]::new(4)
        $row.Margin  = [System.Windows.Thickness]::new(0, 2, 0, 2)
        $row.Padding = [System.Windows.Thickness]::new(8, 5, 8, 5)
        $row.Cursor  = [System.Windows.Input.Cursors]::Hand
        $rowBgColor = if ($isActive) { '#1F3A2A' } else { '#161B22' }
        $row.Background = [System.Windows.Media.SolidColorBrush]::new(
            [System.Windows.Media.ColorConverter]::ConvertFromString($rowBgColor))
        $dp = [System.Windows.Controls.DockPanel]::new()
        $dot = [System.Windows.Controls.TextBlock]::new()
        $dot.Text     = if ($isActive) { "●  " } else { if ($loaded) { "◉  " } else { "○  " } }
        $dot.FontSize = 9
        $dot.Margin   = [System.Windows.Thickness]::new(0, 0, 4, 0)
        $dot.VerticalAlignment = 'Center'
        $dotFgColor = if ($isActive) { '#3FB950' } elseif ($loaded) { '#58A6FF' } else { '#8B949E' }
        $dot.Foreground = [System.Windows.Media.SolidColorBrush]::new(
            [System.Windows.Media.ColorConverter]::ConvertFromString($dotFgColor))
        $lbl = [System.Windows.Controls.TextBlock]::new()
        $lbl.Text         = if ($badge) { "$badge $displayName" } else { $displayName }
        $lbl.FontSize     = 10
        $lbl.TextTrimming = 'CharacterEllipsis'
        $lbl.VerticalAlignment = 'Center'
        $lblFgColor = if ($isActive) { '#E6EDF3' } elseif ($loaded) { '#C9D1D9' } else { '#8B949E' }
        $lbl.Foreground = [System.Windows.Media.SolidColorBrush]::new(
            [System.Windows.Media.ColorConverter]::ConvertFromString($lblFgColor))
        $dp.Children.Add($dot) | Out-Null
        $dp.Children.Add($lbl) | Out-Null
        $row.Child = $dp
        $capturedKey = $selectKey
        $row.Add_MouseLeftButtonUp(({
            $script:ActiveModel = $capturedKey
            Populate-Models
        }).GetNewClosure())
        $row.Add_MouseEnter(({
            if ($script:ActiveModel -ne $capturedKey) {
                $this.Background = [System.Windows.Media.SolidColorBrush]::new(
                    [System.Windows.Media.ColorConverter]::ConvertFromString('#1C2128'))
            }
        }).GetNewClosure())
        $row.Add_MouseLeave(({
            if ($script:ActiveModel -ne $capturedKey) {
                $this.Background = [System.Windows.Media.SolidColorBrush]::new(
                    [System.Windows.Media.ColorConverter]::ConvertFromString('#161B22'))
            }
        }).GetNewClosure())
        $modelPanel.Children.Add($row) | Out-Null
    }

    function Add-Separator {
        $sep = [System.Windows.Controls.Separator]::new()
        $sep.Margin     = [System.Windows.Thickness]::new(4, 3, 4, 3)
        $sep.Background = [System.Windows.Media.SolidColorBrush]::new(
            [System.Windows.Media.ColorConverter]::ConvertFromString('#21262D'))
        $modelPanel.Children.Add($sep) | Out-Null
    }

    # ── Section 1: SW-1 Swarm status (live TCP checks) ────────────────────────
    Add-SectionHeader "SW-1 SWARM"
    foreach ($entry in $script:SwarmPorts.GetEnumerator()) {
        $svcName = $entry.Key
        $port    = $entry.Value
        $alive   = Test-TcpPort $port
        $stRow = [System.Windows.Controls.Border]::new()
        $stRow.Margin  = [System.Windows.Thickness]::new(0, 1, 0, 1)
        $stRow.Padding = [System.Windows.Thickness]::new(8, 2, 8, 2)
        $stDp  = [System.Windows.Controls.DockPanel]::new()
        $stDot = [System.Windows.Controls.TextBlock]::new()
        $stDot.Text     = "● "
        $stDot.FontSize = 8
        $stDot.Foreground = [System.Windows.Media.SolidColorBrush]::new(
            [System.Windows.Media.ColorConverter]::ConvertFromString(
                ($alive ? '#3FB950' : '#484F58')))
        $stDot.VerticalAlignment = 'Center'
        $stLbl = [System.Windows.Controls.TextBlock]::new()
        $stLbl.Text     = "$svcName :$port"
        $stLbl.FontSize = 9
        $stLbl.Foreground = [System.Windows.Media.SolidColorBrush]::new(
            [System.Windows.Media.ColorConverter]::ConvertFromString(
                ($alive ? '#8B949E' : '#484F58')))
        $stLbl.VerticalAlignment = 'Center'
        $stDp.Children.Add($stDot) | Out-Null
        $stDp.Children.Add($stLbl) | Out-Null
        $stRow.Child = $stDp
        $modelPanel.Children.Add($stRow) | Out-Null
    }
    Add-Separator

    # ── Section 2: LM Studio live models ──────────────────────────────────────
    Add-SectionHeader "LM STUDIO"
    Fetch-LmStudioModels
    if ($script:LmStudioModels.Count -gt 0) {
        foreach ($m in $script:LmStudioModels) {
            Add-ModelRow -displayName $m.Id -selectKey $m.Id -loaded $m.Loaded -badge '⚡'
        }
    } else {
        $noLm = [System.Windows.Controls.TextBlock]::new()
        $noLm.Text      = '  not connected'
        $noLm.Foreground = [System.Windows.Media.SolidColorBrush]::new(
            [System.Windows.Media.ColorConverter]::ConvertFromString('#484F58'))
        $noLm.FontSize  = 10
        $noLm.Margin    = [System.Windows.Thickness]::new(8, 2, 4, 2)
        $modelPanel.Children.Add($noLm) | Out-Null
    }
    Add-Separator

    # ── Section 3: Local model files ──────────────────────────────────────────
    $files = @()
    # tiny.x from SHARDS_HOME
    $tinyX = Join-Path $script:ShardsHome 'tiny.x'
    if (Test-Path $tinyX) {
        $files += [System.IO.FileInfo]::new($tinyX)
    }
    if (Test-Path $modelsDir) {
        $files += Get-ChildItem $modelsDir -File |
                  Where-Object { $_.Extension -in @('.gguf', '.zst', '.bin') }
    }
    $files += Get-ChildItem $shardsDir -File |
              Where-Object { $_.Extension -eq '.s7' }
    if (Test-Path $superDir) {
        $files += Get-ChildItem $superDir -File |
                  Where-Object { $_.Extension -eq '.s7' }
    }
    $files = $files | Sort-Object Name

    if ($files.Count -gt 0) {
        Add-SectionHeader "LOCAL MODELS"
        foreach ($f in $files) {
            $name  = $f.Name
            $badge = Get-BackendLabel $name
            Add-ModelRow -displayName $name -selectKey $name -loaded $false -badge $badge
        }
    }
}

$lmStudioBtn.Add_Click({
    $script:LmStudioEnabled = -not $script:LmStudioEnabled
    Update-LmBtn
    Populate-Models
})

$refreshModelsBtn.Add_Click({ Populate-Models })

# ── Chat bubble helpers ────────────────────────────────────────────────────────
function New-Bubble([string]$text, [string]$bgHex, [string]$fgHex = '#E6EDF3', [bool]$right = $false) {
    $br = [System.Windows.Controls.Border]::new()
    $br.CornerRadius = [System.Windows.CornerRadius]::new(10)
    $br.Margin    = [System.Windows.Thickness]::new(0, 4, 0, 0)
    $br.Padding   = [System.Windows.Thickness]::new(12, 8, 12, 8)
    $br.MaxWidth  = 580
    $br.Background = [System.Windows.Media.SolidColorBrush]::new(
        [System.Windows.Media.ColorConverter]::ConvertFromString($bgHex))
    $tb = [System.Windows.Controls.TextBlock]::new()
    $tb.Text        = $text
    $tb.Foreground  = [System.Windows.Media.SolidColorBrush]::new(
        [System.Windows.Media.ColorConverter]::ConvertFromString($fgHex))
    $tb.FontSize     = 13
    $tb.TextWrapping = 'Wrap'
    $br.Child = $tb
    $dp = [System.Windows.Controls.DockPanel]::new()
    $dp.HorizontalAlignment = if ($right) { 'Right' } else { 'Left' }
    $dp.Children.Add($br) | Out-Null
    return $dp
}

function Add-UserMsg([string]$text) {
    $feed.Children.Add((New-Bubble $text '#1F6FEB' '#FFFFFF' $true)) | Out-Null
    $scroll.ScrollToBottom()
}

function Add-AiMsg([string]$text) {
    $feed.Children.Add((New-Bubble $text '#21262D' '#E6EDF3' $false)) | Out-Null
    $scroll.ScrollToBottom()
}

function Add-ActionMsg([string]$text) {
    $tb = [System.Windows.Controls.TextBlock]::new()
    $tb.Text       = "  ⚡ $text"
    $tb.Foreground = [System.Windows.Media.SolidColorBrush]::new(
        [System.Windows.Media.ColorConverter]::ConvertFromString('#58A6FF'))
    $tb.FontSize = 11
    $tb.Margin   = [System.Windows.Thickness]::new(4, 6, 0, 2)
    $feed.Children.Add($tb) | Out-Null
    $scroll.ScrollToBottom()
}

# ── Multi-select options ───────────────────────────────────────────────────────
function Show-Options([string[]]$choices) {
    $optWrap.Children.Clear()
    foreach ($c in $choices) {
        $btn = [System.Windows.Controls.Button]::new()
        $btn.Content          = $c
        $btn.Background       = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromRgb(33,38,45))
        $btn.Foreground       = [System.Windows.Media.Brushes]::White
        $btn.BorderBrush      = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromRgb(48,54,61))
        $btn.BorderThickness  = [System.Windows.Thickness]::new(1)
        $btn.Margin           = [System.Windows.Thickness]::new(0,0,8,4)
        $btn.Padding          = [System.Windows.Thickness]::new(14,6,14,6)
        $btn.Cursor           = [System.Windows.Input.Cursors]::Hand
        $captured = $c
        $btn.Add_Click({
            $optPanel.Visibility = 'Collapsed'
            switch ($captured) {
                'Run stats'            { Invoke-CLI 'stats' }
                'Ingest shards folder'  { Start-FullIngest }
                'Ingest real data'      { Start-RealDataIngest }
                'Train structural MoE'  { Start-MoETraining }
                'Show weights path'     { Add-AiMsg "Weights: ..\models\qwen2-0_5b-instruct-q8_0.gguf" }
                'Help'                  { Invoke-CLI 'help' }
                default                 { Submit-Input $captured }
            }
        })
        $optWrap.Children.Add($btn) | Out-Null
    }
    $optPanel.Visibility = 'Visible'
}

# ── Todo panel ─────────────────────────────────────────────────────────────────
$script:TodosFile = Join-Path $PSScriptRoot 'micronaut-todos.json'
$script:Todos     = [System.Collections.Generic.List[hashtable]]::new()

function Save-Todos {
    $arr = $script:Todos | ForEach-Object { [ordered]@{ text = $_.text; status = $_.status } }
    $arr | ConvertTo-Json -Depth 3 | Set-Content -Path $script:TodosFile -Encoding UTF8
}

function Load-Todos {
    if (-not (Test-Path $script:TodosFile)) { return }
    try {
        $raw = Get-Content $script:TodosFile -Raw | ConvertFrom-Json
        $script:Todos.Clear()
        foreach ($item in $raw) {
            $script:Todos.Add(@{ text = $item.text; status = $item.status })
        }
    } catch { <# corrupt file — ignore, start fresh #> }
}

function New-TodoCard([string]$text, [string]$status) {
    $borderColor = switch ($status) {
        'active' { [System.Windows.Media.Color]::FromRgb(0,220,120)  }
        'done'   { [System.Windows.Media.Color]::FromRgb(48,54,61)   }
        default  { [System.Windows.Media.Color]::FromRgb(56,68,77)   }
    }
    $brush = [System.Windows.Media.SolidColorBrush]::new($borderColor)

    if ($status -eq 'active') {
        $anim = [System.Windows.Media.Animation.ColorAnimation]::new()
        $anim.From            = [System.Windows.Media.Color]::FromRgb(0,255,140)
        $anim.To              = [System.Windows.Media.Color]::FromRgb(0,70,40)
        $anim.Duration        = [System.Windows.Duration]::new([TimeSpan]::FromSeconds(0.85))
        $anim.AutoReverse     = $true
        $anim.RepeatBehavior  = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $brush.BeginAnimation([System.Windows.Media.SolidColorBrush]::ColorProperty, $anim)
    }

    $border = [System.Windows.Controls.Border]::new()
    $border.CornerRadius    = [System.Windows.CornerRadius]::new(6)
    $border.Margin          = [System.Windows.Thickness]::new(0,0,0,6)
    $border.Padding         = [System.Windows.Thickness]::new(10,8,10,8)
    $border.BorderThickness = [System.Windows.Thickness]::new(1)
    $border.BorderBrush     = $brush
    $border.Background      = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromRgb(22,27,34))

    $sp = [System.Windows.Controls.StackPanel]::new()

    if ($status -eq 'active') {
        $lbl = [System.Windows.Controls.TextBlock]::new()
        $lbl.Text       = '▶  ACTIVE'
        $lbl.FontSize   = 9
        $lbl.FontWeight = 'Bold'
        $lbl.Foreground = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromRgb(0,220,120))
        $lbl.Margin     = [System.Windows.Thickness]::new(0,0,0,4)
        $sp.Children.Add($lbl) | Out-Null
    }

    $tb = [System.Windows.Controls.TextBlock]::new()
    $tb.Text = switch ($status) {
        'done'    { "✓  $text" }
        'active'  { $text }
        default   { "→  $text" }
    }
    $tb.Foreground  = if ($status -eq 'done') {
        [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromRgb(80,92,104))
    } else { [System.Windows.Media.Brushes]::White }
    $tb.FontSize    = 12
    $tb.TextWrapping = 'Wrap'
    $sp.Children.Add($tb) | Out-Null

    $border.Child = $sp
    return $border
}

function Refresh-Todos {
    $todoPanel.Children.Clear()
    foreach ($g in @('active','next','done')) {
        foreach ($t in ($script:Todos | Where-Object { $_.status -eq $g })) {
            $todoPanel.Children.Add((New-TodoCard $t.text $t.status)) | Out-Null
        }
    }
}

function Add-Todo([string]$text, [string]$status = 'next') {
    $script:Todos.Add(@{ text = $text; status = $status })
    Refresh-Todos
}

function Set-ActiveTodo([int]$index) {
    for ($i = 0; $i -lt $script:Todos.Count; $i++) {
        if ($script:Todos[$i].status -eq 'active') {
            $script:Todos[$i] = @{ text = $script:Todos[$i].text; status = 'done' }
        }
    }
    if ($index -ge 0 -and $index -lt $script:Todos.Count) {
        $script:Todos[$index] = @{ text = $script:Todos[$index].text; status = 'active' }
    }
    Refresh-Todos
}

# ── Background CLI runner (Start-ThreadJob + DispatcherTimer) ──────────────────
# mode "args" : micronaut.exe <cmd> <args>   (query/train/ingest-jsonl/help/call)
# mode "pipe" : echo "cmd\nexit" | micronaut.exe  (stats/save/load/weight)
function Start-CliTask {
    param([string]$cliArgs, [int]$timeoutMs = 30000, [scriptblock]$onResult,
          [string]$mode = 'args')
    $exe = $CliPath
    $job = Start-ThreadJob -ScriptBlock {
        param($exe, $ca, $to, $m)
        if (-not (Test-Path $exe)) { return "[error] CLI not found: $exe" }
        try {
            $psi = [System.Diagnostics.ProcessStartInfo]::new()
            $psi.FileName               = $exe
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError  = $true
            $psi.UseShellExecute        = $false
            $psi.CreateNoWindow         = $true
            $psi.EnvironmentVariables['MICRONAUT_HOME'] = 'C:\Users\canna\.micronauts\models\micronauts'

            if ($m -eq 'pipe') {
                # K-shell stdin pipe: send command + exit, filter prompt lines
                $psi.RedirectStandardInput = $true
                $psi.Arguments            = ''
            } else {
                $psi.Arguments = $ca
            }

            $p = [System.Diagnostics.Process]::Start($psi)
            if ($m -eq 'pipe') {
                $p.StandardInput.WriteLine($ca)
                $p.StandardInput.WriteLine('exit')
                $p.StandardInput.Close()
            }

            $outTask = $p.StandardOutput.ReadToEndAsync()
            $errTask = $p.StandardError.ReadToEndAsync()
            $p.WaitForExit($to) | Out-Null
            if (-not $p.HasExited) { try { $p.Kill() } catch {} }

            $out = $outTask.Result
            $err = $errTask.Result

            # Strip K-shell prompt lines and banner from pipe output
            if ($m -eq 'pipe') {
                $out = ($out -split "`n" |
                    Where-Object { $_ -notmatch '^ksh>' -and
                                   $_ -notmatch '^micronaut-cli' -and
                                   $_ -notmatch "^home:" -and
                                   $_ -notmatch "^type 'help'" }) -join "`n"
            }

            if ($out.Trim()) { $out.Trim() }
            elseif ($err.Trim()) { "[stderr] $($err.Trim())" }
            else { '(no response)' }
        } catch { "[exception] $_" }
    } -ArgumentList $exe, $cliArgs, $timeoutMs, $mode

    $tmr = [System.Windows.Threading.DispatcherTimer]::new()
    $tmr.Interval = [TimeSpan]::FromMilliseconds(150)
    $tmr.Add_Tick(({
        if ($job.State -in 'Completed','Failed','Stopped') {
            $tmr.Stop()
            $result = (Receive-Job $job -ErrorAction SilentlyContinue) -join "`n"
            Remove-Job $job -Force
            & $onResult $result.Trim()
        }
    }).GetNewClosure())
    $tmr.Start()
}

# ── Router task — runs ask.py (router.py chain: micronaut → LM Studio → Ollama) ─
function Start-RouterTask {
    param(
        [string]$prompt,
        [int]$timeoutMs    = 45000,
        [string]$backend   = 'auto',   # auto | brain | lmstudio | ollama
        [string]$model     = '',       # empty = auto-detect
        [scriptblock]$onResult
    )

    # UI-1 REST API URL (Start server with: python bots.py --serve)
    $url = "http://localhost:8000/dispatch"
    $bodyObj = @{
        prompt = $prompt
        backend = $backend
        model = $model
    }
    $body = $bodyObj | ConvertTo-Json

    $job = Start-ThreadJob -ScriptBlock {
        param($url, $body, $to)
        try {
            # UI-1 micronaut server expects POST /dispatch
            $resp = Invoke-RestMethod -Uri $url -Method Post -Body $body -ContentType "application/json" -TimeoutSec ($to / 1000)
            
            # Format response for chat app
            if ($resp.response) {
                $out = $resp.response
            } elseif ($resp.code) {
                $out = "Generated UI code ($($resp.mode)):`n$($resp.code)"
            } elseif ($resp.message) {
                $out = $resp.message
            } else {
                $out = $resp | ConvertTo-Json
            }
            
            # Identify backend in the footer
            "$out`n[backend: UI-1]"
        } catch {
            "[error] REST API call failed: $($_.Exception.Message)`n[backend: error]"
        }
    } -ArgumentList $url, $body, $timeoutMs

    $tmr = [System.Windows.Threading.DispatcherTimer]::new()
    $tmr.Interval = [TimeSpan]::FromMilliseconds(150)
    $tmr.Add_Tick(({
        if ($job.State -in 'Completed','Failed','Stopped') {
            $tmr.Stop()
            $result = (Receive-Job $job -ErrorAction SilentlyContinue) -join "`n"
            Remove-Job $job -Force
            & $onResult $result.Trim()
        }
    }).GetNewClosure())
    $tmr.Start()
}

# ── CLI integration ────────────────────────────────────────────────────────────

# Safe arithmetic interceptor — handles expressions like "2+2", "10 / 3", "2^8"
# before the query reaches the n-gram brain (which cannot do arithmetic).
function Resolve-MathExpr([string]$text) {
    # Strip common question wrappers and isolate the math expression
    $clean = $text -replace '(?i)(what\s+(is|does|equals?|=)|hello[,\s]*|please[,\s]*|calculate|compute|eval(uate)?|=\s*\?|\?)', ' '
    $clean = $clean.Trim()

    # Match: one or more operands joined by +  -  *  /  ^  %  with optional parens/spaces
    if ($clean -match '^\s*([\d\s\.\+\-\*\/\^\%\(\)]+)\s*$') {
        $expr = $matches[1].Trim()
        # Secondary safety: must contain at least one operator and one digit
        if ($expr -match '\d' -and $expr -match '[\+\-\*\/\^\%]') {
            # PowerShell uses ** for power; replace ^ → [Math]::Pow inline is complex,
            # so use Invoke-Expression which handles + - * / % and parens natively.
            # Replace ^ with [Math]::Pow(a,b) would need full AST — skip ^ for now
            # and just let PS evaluate what it can.
            $safe = $expr -replace '\^', ''   # strip unsupported ^ rather than wrong result
            if ($safe -match '\d' -and $safe -match '[\+\-\*\/\%]') {
                try {
                    $result = Invoke-Expression $safe
                    return [string]$result
                } catch { }
            }
        }
    }
    return $null
}

function Send-ToAI([string]$text) {
    if ([string]::IsNullOrWhiteSpace($text)) { return }
    Add-UserMsg $text
    Set-Busy
    $inputBox.Text = ''
    $optPanel.Visibility = 'Collapsed'

    # Math shortcut: intercept arithmetic before hitting the n-gram brain
    $mathResult = Resolve-MathExpr $text
    if ($null -ne $mathResult) {
        Add-AiMsg "= $mathResult"
        Set-Ready
        return
    }

    $routeBackend = if ($script:LmStudioEnabled) { 'auto' } else { 'brain' }
    $routeModel   = if ($script:ActiveModel) { $script:ActiveModel } else { '' }
    Start-RouterTask -prompt $text -timeoutMs 45000 -backend $routeBackend -model $routeModel -onResult {
        param($r)
        # Split reply lines from the trailing [backend: ...] tag
        $allLines   = $r -split "`n"
        $backendTag = $allLines | Where-Object { $_ -match '^\[backend:' } | Select-Object -Last 1
        $reply      = ($allLines | Where-Object { $_ -notmatch '^\[backend:' }) -join "`n"
        if (-not $reply.Trim()) { $reply = $r }   # safety: show raw if parsing failed

        $backend = ''
        if ($backendTag -match '\[backend:\s*(.+)\]') { $backend = $matches[1].Trim() }

        Add-AiMsg $reply.Trim()
        if ($backend -and $backend -ne 'error') {
            Add-ActionMsg "via $backend"
        }

        # Auto-show options if reply contains a numbered list (2-8 items)
        $numLines = ($reply -split "`n") | Where-Object { $_ -match '^\s*\d+[\.\)]\s+\S' }
        if ($numLines.Count -ge 2 -and $numLines.Count -le 8) {
            Show-Options ($numLines | ForEach-Object { ($_ -replace '^\s*\d+[\.\)]\s+','').Trim() })
        } elseif ($reply -match '\?options\[([^\]]+)\]') {
            Show-Options ($matches[1] -split ',' | ForEach-Object { $_.Trim() })
        }
        Set-Ready
    }
}

# ── Multi-step ingest pipelines ────────────────────────────────────────────────
$script:ShardsRoot = 'C:\Users\canna\.micronauts\models\micronauts\agentic-micronauts'
$script:TrainingDir = "$script:ShardsRoot\micronaut\training"
$script:RealData    = "$script:TrainingDir\real_data"
$script:XshardPy   = "$script:ShardsRoot\MX-2\xshard_ingest.py"
$script:MX2Dir      = "$script:ShardsRoot\MX-2"

function Start-RealDataIngest {
    Add-ActionMsg 'ingest: sft_mixed.jsonl + rlhf_pairs.jsonl'
    Set-Busy
    $exe  = $CliPath
    $sft  = "$script:RealData\sft_mixed.jsonl"
    $rlhf = "$script:RealData\rlhf_pairs.jsonl"
    $mh   = $script:MX2Dir
    $job  = Start-ThreadJob -ScriptBlock {
        param($exe, $sft, $rlhf, $mh)
        $env:MICRONAUT_HOME = $mh
        $out = @()
        foreach ($f in @($sft, $rlhf)) {
            if (-not (Test-Path $f)) { $out += "[skip] not found: $f"; continue }
            $p = [System.Diagnostics.Process]::Start([System.Diagnostics.ProcessStartInfo]@{
                FileName = $exe; Arguments = "ingest-jsonl `"$f`""
                RedirectStandardOutput = $true; RedirectStandardError = $true
                UseShellExecute = $false; CreateNoWindow = $true
                EnvironmentVariables = @{'MICRONAUT_HOME'=$mh}
            })
            # Append MICRONAUT_HOME to the process env (PS doesn't merge above cleanly)
            $p.StartInfo.EnvironmentVariables['MICRONAUT_HOME'] = $mh
            $stdOut = $p.StandardOutput.ReadToEndAsync()
            $stdErr = $p.StandardError.ReadToEndAsync()
            $p.WaitForExit(600000) | Out-Null
            $txt = $stdOut.Result + $stdErr.Result
            $out += "[$(Split-Path $f -Leaf)] $($txt.Trim())"
        }
        $out -join "`n"
    } -ArgumentList $exe, $sft, $rlhf, $mh

    $tmr = [System.Windows.Threading.DispatcherTimer]::new()
    $tmr.Interval = [TimeSpan]::FromSeconds(1)
    $tmr.Add_Tick({
        if ($job.State -in 'Completed','Failed','Stopped') {
            $tmr.Stop()
            $r = $job | Receive-Job -Wait -AutoRemoveJob
            Add-AiMsg ($r -replace '\s+',' ')
            Set-Ready
        }
    }.GetNewClosure())
    $tmr.Start()
}

function Start-FullIngest {
    Add-ActionMsg 'ingest: xshard corpus (all domains)'
    Set-Busy
    $py   = $script:XshardPy
    $root = $script:ShardsRoot
    $mh   = $script:MX2Dir
    $job  = Start-ThreadJob -ScriptBlock {
        param($py, $root, $mh)
        if (-not (Test-Path $py)) { return "[error] xshard_ingest.py not found: $py" }
        $p = [System.Diagnostics.Process]::Start([System.Diagnostics.ProcessStartInfo]@{
            FileName = 'python'; Arguments = "`"$py`" `"$root`" --home `"$mh`""
            RedirectStandardOutput = $true; RedirectStandardError = $true
            UseShellExecute = $false; CreateNoWindow = $true
        })
        $stdOut = $p.StandardOutput.ReadToEndAsync()
        $stdErr = $p.StandardError.ReadToEndAsync()
        $p.WaitForExit(7200000) | Out-Null   # 2hr max for 309 shards
        ($stdOut.Result + $stdErr.Result).Trim()
    } -ArgumentList $py, $root, $mh

    $tmr = [System.Windows.Threading.DispatcherTimer]::new()
    $tmr.Interval = [TimeSpan]::FromSeconds(2)
    $tmr.Add_Tick({
        if ($job.State -in 'Completed','Failed','Stopped') {
            $tmr.Stop()
            $r = $job | Receive-Job -Wait -AutoRemoveJob
            # Show last 3 lines (summary) to avoid flooding chat
            $lines = ($r -split "`n") | Where-Object { $_ -match '\S' }
            Add-AiMsg ($lines | Select-Object -Last 4 | Out-String).Trim()
            Set-Ready
        }
    }.GetNewClosure())
    $tmr.Start()
}

function Start-MoETraining {
    Add-ActionMsg 'train: StructuralMoE 96m'
    Set-Busy
    $trainDir = $script:TrainingDir
    $cfgFile  = "$trainDir\configs\micronaut_96m.json"
    $dataset  = "$trainDir\sample_data\glyph_programs.jsonl"
    $outFile  = "$trainDir\out\model.pt"
    $realDs   = "$trainDir\real_data\sft_mixed.jsonl"
    # Use real data JSONL if available (for text→glyph synthesis), else sample
    if (Test-Path $realDs) { $dataset = $realDs }
    $job = Start-ThreadJob -ScriptBlock {
        param($trainDir, $cfg, $ds, $out)
        Push-Location $trainDir
        $p = [System.Diagnostics.Process]::Start([System.Diagnostics.ProcessStartInfo]@{
            FileName = 'python'; Arguments = "train_moe.py --config `"$cfg`" --dataset `"$ds`" --save `"$out`" --steps 200"
            RedirectStandardOutput = $true; RedirectStandardError = $true
            UseShellExecute = $false; CreateNoWindow = $true
            WorkingDirectory = $trainDir
        })
        $stdOut = $p.StandardOutput.ReadToEndAsync()
        $stdErr = $p.StandardError.ReadToEndAsync()
        $p.WaitForExit(1800000) | Out-Null  # 30min max
        Pop-Location
        ($stdOut.Result + $stdErr.Result).Trim()
    } -ArgumentList $trainDir, $cfgFile, $dataset, $outFile

    $tmr = [System.Windows.Threading.DispatcherTimer]::new()
    $tmr.Interval = [TimeSpan]::FromSeconds(3)
    $tmr.Add_Tick({
        if ($job.State -in 'Completed','Failed','Stopped') {
            $tmr.Stop()
            $r = $job | Receive-Job -Wait -AutoRemoveJob
            $lines = ($r -split "`n") | Where-Object { $_ -match '\S' }
            Add-AiMsg ($lines | Select-Object -Last 6 | Out-String).Trim()
            Set-Ready
        }
    }.GetNewClosure())
    $tmr.Start()
}

function Invoke-CLI([string]$command, [string]$arg = '') {
    Add-ActionMsg "$command$(if ($arg) { " $arg" })"
    Set-Busy
    # Commands handled as CLI args (single-shot exit)
    $argsMode = $command -in @('query','train','ingest-jsonl','help','--help','call','--version')
    if ($argsMode) {
        $ca = if ($arg) { "$command `"$arg`"" } else { $command }
        Start-CliTask -cliArgs $ca -timeoutMs 60000 -mode 'args' -onResult {
            param($r); Add-AiMsg $r; Set-Ready
        }
    } else {
        # K-shell stdin pipe (stats, save, load, weight, etc.)
        $ca = if ($arg) { "$command $arg" } else { $command }
        Start-CliTask -cliArgs $ca -timeoutMs 15000 -mode 'pipe' -onResult {
            param($r); Add-AiMsg $r; Set-Ready
        }
    }
}

# ── Command router (single entry from input bar + option buttons) ──────────────
function Submit-Input([string]$raw) {
    $t = $raw.Trim()
    if ([string]::IsNullOrWhiteSpace($t)) { return }
    switch -Regex ($t) {
        '^stats$'                   { Invoke-CLI 'stats' }
        '^help$'                    { Invoke-CLI 'help' }
        '^save$'                    { Invoke-CLI 'save' }
        '^load$'                    { Invoke-CLI 'load' }
        '^ingest(-jsonl)?\s+(.+)$'  { Invoke-CLI 'ingest-jsonl' $matches[2].Trim() }
        '^train\s+(.+)$'            { Invoke-CLI 'train' $matches[1].Trim() }
        '^call\s+(.+)$'             { Invoke-CLI 'call'  $matches[1].Trim() }
        '^weight\s+(.+)$'           { Invoke-CLI 'weight' $matches[1].Trim() }
        '^todo add\s+(.+)$'         {
            Add-Todo $matches[1].Trim()
            Save-Todos
            Add-ActionMsg "todo added"
        }
        '^todo done\s+(\d+)$'      {
            $i = [int]$matches[1] - 1
            if ($i -ge 0 -and $i -lt $script:Todos.Count) {
                $script:Todos[$i] = @{ text = $script:Todos[$i].text; status = 'done' }
                Refresh-Todos; Save-Todos; Add-ActionMsg "todo $($matches[1]) done"
            }
        }
        '^todo next\s+(\d+)$'      { Set-ActiveTodo ([int]$matches[1]-1); Save-Todos }
        default                     { Send-ToAI $t }
    }
}

# ── Seed todos (load from file, or use defaults) ───────────────────────────────
Load-Todos
if ($script:Todos.Count -eq 0) {
    Add-Todo 'Scaffold MX-2 manifest'          'done'
    Add-Todo 'Wire bots.py to native CLI'      'done'
    Add-Todo 'Launch WPF chat UI'              'done'
    Add-Todo 'Hook ingest/train commands'      'done'
    Add-Todo 'Persist todo state to JSON'      'done'
    Add-Todo 'Add WPF question/options widget' 'active'
    Save-Todos
} else {
    Refresh-Todos
}

# ── Bindings ───────────────────────────────────────────────────────────────────
$sendBtn.Add_Click({ Submit-Input $inputBox.Text })
$inputBox.Add_KeyDown({
    if ($_.Key -eq 'Return') { Submit-Input $inputBox.Text }
})

# ── Intro message ──────────────────────────────────────────────────────────────
Add-AiMsg "MX-2 Shard AI online.`nAsk anything, or use commands: stats · help · ingest <path> · train <text> · todo add <text> · todo done <n>"
Add-ActionMsg 'native CLI ready'

# Check if brain has been trained — look for ngrams.unigram.tsv in MX-2/
$brainFile = 'C:\Users\canna\.micronauts\models\micronauts'
$hasBrain  = (Test-Path "$brainFile\ngrams.unigram.tsv")
if (-not $hasBrain) {
    Add-AiMsg "⚠️  Brain is empty — no training data yet.`nClick 'Ingest shards folder' to train on the shard corpus, then queries will respond."
    Show-Options @('Ingest shards folder', 'Run stats', 'Help')
} else {
    Show-Options @('Run stats', 'Ingest shards folder', 'Show weights path', 'Help')
}

# ── Launch ─────────────────────────────────────────────────────────────────────
Populate-Models
[void]$window.ShowDialog()

# ===== AUTO-GENERATED ROUTE STUBS (2026-04-16T09:24:23.039258) =====
<!-- Service Endpoints (stub) -->
<routes>
</routes>

