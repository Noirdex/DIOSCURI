# DIOSCURI Launcher — WPF splash that syncs git, starts Docker, opens app.
# Compiled to DIOSCURI.exe via ps2exe. Edit BRANDING block to retune.

$BRANDING = @{
    Name        = "DIOSCURI"
    Accent      = "#ff3b30"
    AccentDark  = "#cc2a26"
    Bg          = "#0a0a0a"
    BgSurface   = "#141414"
    Url         = "http://localhost:7000"
}

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location -LiteralPath $RepoRoot

Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase, System.Xaml

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="$($BRANDING.Name) Launcher" Height="360" Width="480"
        WindowStartupLocation="CenterScreen" ResizeMode="NoResize"
        WindowStyle="SingleBorderWindow" Background="$($BRANDING.Bg)" Foreground="#e8e8e8">
  <Window.Resources>
    <Style x:Key="H1" TargetType="TextBlock">
      <Setter Property="Foreground" Value="$($BRANDING.Accent)"/>
      <Setter Property="FontSize" Value="30"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="HorizontalAlignment" Value="Center"/>
      <Setter Property="Margin" Value="0,28,0,0"/>
    </Style>
    <Style x:Key="Sub" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#888"/>
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="HorizontalAlignment" Value="Center"/>
      <Setter Property="Margin" Value="0,2,0,18"/>
    </Style>
    <Style x:Key="Status" TargetType="TextBlock">
      <Setter Property="Foreground" Value="#cfcfcf"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="HorizontalAlignment" Value="Center"/>
      <Setter Property="Margin" Value="0,0,0,10"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
    </Style>
  </Window.Resources>
  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>
    <TextBlock Grid.Row="0" Style="{StaticResource H1}" Text="$($BRANDING.Name)"/>
    <TextBlock Grid.Row="1" Style="{StaticResource Sub}" Text="launcher"/>
    <TextBlock Grid.Row="2" Style="{StaticResource Status}" x:Name="StatusText" Text="Inicializando..."/>
    <ProgressBar Grid.Row="3" x:Name="Progress" Height="6" Margin="40,0,40,14"
                 Minimum="0" Maximum="100" Value="0" Foreground="$($BRANDING.Accent)"
                 Background="#222" BorderThickness="0"/>
    <StackPanel Grid.Row="5" Margin="0,0,0,22" Orientation="Horizontal" HorizontalAlignment="Center">
      <Button x:Name="StopBtn" Content="Detener y cerrar" Width="150" Height="32"
              Margin="0,0,10,0" Background="$($BRANDING.AccentDark)" Foreground="White"
              BorderThickness="0" Visibility="Collapsed" FontWeight="SemiBold"/>
      <Button x:Name="CloseBtn" Content="Cerrar" Width="120" Height="32"
              Background="#222" Foreground="#cfcfcf" BorderThickness="0" Visibility="Collapsed"/>
      <Button x:Name="LogsBtn" Content="Abrir logs" Width="120" Height="32"
              Background="#222" Foreground="#cfcfcf" BorderThickness="0" Visibility="Collapsed"/>
    </StackPanel>
  </Grid>
</Window>
"@

$reader = (New-Object System.Xml.XmlNodeReader $xaml)
$Window = [System.Windows.Markup.XamlReader]::Load($reader)
$StatusText = $Window.FindName("StatusText")
$Progress    = $Window.FindName("Progress")
$StopBtn     = $Window.FindName("StopBtn")
$CloseBtn    = $Window.FindName("CloseBtn")
$LogsBtn     = $Window.FindName("LogsBtn")

$shared = [hashtable]::Synchronized(@{
    message   = "Inicializando..."
    progress  = 0
    done      = $false
    failed    = $false
    error     = ""
    started   = $false
})

function Find-Chrome {
    $paths = @(
        "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
        "$env:LocalAppData\Google\Chrome\Application\chrome.exe",
        "$env:LocalAppData\Chromium\Application\chrome.exe"
    )
    foreach ($p in $paths) { if ($p -and (Test-Path $p)) { return $p } }
    try {
        $reg = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe" -ErrorAction SilentlyContinue
        if ($reg -and $reg.'(default)') { return $reg.'(default)' }
        $reg2 = Get-ItemProperty "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe" -ErrorAction SilentlyContinue
        if ($reg2 -and $reg2.'(default)') { return $reg2.'(default)' }
    } catch {}
    return $null
}

function Repair-BrandInjection {
    foreach ($f in @('static\index.html', 'static\login.html')) {
        if (-not (Test-Path $f)) { continue }
        $c = Get-Content $f -Raw -ErrorAction SilentlyContinue
        if ($c -and ($c -notmatch 'brand\.js')) {
            $inject = "  <link rel=""stylesheet"" href=""/static/brand.css"">`n  <script src=""/static/brand.js"" defer></script>`n</head>"
            $c = $c -replace '(?s)</head>', $inject
            Set-Content $f $c -NoNewline
            git add $f 2>$null | Out-Null
        }
    }
}

$workScript = {
    param($shared, $RepoRoot, $BRANDING)
    Set-Location -LiteralPath $RepoRoot

    function Set-Status($m, $p) { $shared.message = $m; $shared.progress = [int]$p }

    function Repair-BrandInjection {
        foreach ($f in @('static\index.html', 'static\login.html')) {
            if (-not (Test-Path $f)) { continue }
            $c = Get-Content $f -Raw -ErrorAction SilentlyContinue
            if ($c -and ($c -notmatch 'brand\.js')) {
                $inject = "  <link rel=""stylesheet"" href=""/static/brand.css"">`n  <script src=""/static/brand.js"" defer></script>`n</head>"
                $c = $c -replace '</head>', $inject
                Set-Content $f $c -NoNewline
                git add $f 2>$null | Out-Null
            }
        }
    }

    try {
        Set-Status "Verificando rama my-brand..." 5
        $cur = git rev-parse --abbrev-ref HEAD 2>$null | Out-String
        if ($cur.Trim() -ne "my-brand") {
            git checkout my-brand 2>&1 | Out-Null
        }

        Set-Status "Buscando actualizaciones..." 12
        git fetch upstream dev 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) {
            git fetch origin dev 2>&1 | Out-Null
        }

        $head = (git rev-parse HEAD 2>$null | Out-String).Trim()
        $upstream = (git rev-parse upstream/dev 2>$null | Out-String).Trim()

        if ($head -and $upstream -and ($head -ne $upstream)) {
$behind = (git rev-list --count HEAD..upstream/dev 2>$null | Out-String).Trim()
            if ($behind -and ([int]$behind -gt 0)) {
                Set-Status "Aplicando $behind actualizacion(es)..." 25
                git rebase upstream/dev 2>&1 | Out-Null
                if ($LASTEXITCODE -ne 0) {
                    git checkout --theirs static\index.html static\login.html 2>&1 | Out-Null
                    Repair-BrandInjection
                    git add -A 2>&1 | Out-Null
                    git rebase --skip 2>&1 | Out-Null
                    if ($LASTEXITCODE -ne 0) {
                        git rebase --abort 2>&1 | Out-Null
                    }
                }
                Repair-BrandInjection
                try { git push origin my-brand --force-with-lease 2>&1 | Out-Null } catch {}
            }
        }
        Repair-BrandInjection

        Set-Status "Levantando contenedores..." 55
        docker compose up -d 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) {
            $shared.failed = $true
            $shared.error = "docker compose up fallo. Revisa Docker Desktop."
            $shared.done = $true
            return
        }

        Set-Status "Esperando servicios saludables..." 75
        $deadline = (Get-Date).AddSeconds(120)
        $healthy = $false
        while ((Get-Date) -lt $deadline) {
            Start-Sleep -Seconds 3
            $ps = docker compose ps --format json 2>$null | Out-String
            if ($LASTEXITCODE -eq 0 -and $ps) {
                $lines = $ps.Trim().Split("`n") | Where-Object { $_.Trim() }
                $allUp = $true
                $count = 0
                foreach ($line in $lines) {
                    try {
                        $obj = $line | ConvertFrom-Json -ErrorAction Stop
                        $count++
                        $state = "$($obj.State) $($obj.Health)"
                        if ($obj.State -ne "running") { $allUp = $false }
                        if ($obj.Health -and $obj.Health -ne "healthy") { $allUp = $false }
                    } catch {}
                }
                if ($count -gt 0 -and $allUp) { $healthy = $true; break }
            }
        }
        if (-not $healthy) {
            $shared.failed = $true
            $shared.error = "Los servicios no estuvieron saludables tras 120s."
            $shared.done = $true
            return
        }

        Set-Status "Abriendo $($BRANDING.Name)..." 92
        $chrome = Find-Chrome
        if ($chrome) {
            Start-Process -FilePath $chrome -ArgumentList "--app=$($BRANDING.Url)"
        } else {
            Start-Process $BRANDING.Url
        }

        Start-Sleep -Seconds 2
        Set-Status "$($BRANDING.Name) corriendo" 100
        $shared.started = $true
        $shared.done = $true
    } catch {
        $shared.failed = $true
        $shared.error = $_.Exception.Message
        $shared.done = $true
    }
}

$runspace = [runspacefactory]::CreateRunspace()
$runspace.Open()
$runspace.SessionStateProxy.SetVariable("shared", $shared)
$runspace.SessionStateProxy.SetVariable("RepoRoot", $RepoRoot)
$runspace.SessionStateProxy.SetVariable("BRANDING", $BRANDING)
$ps = [powershell]::Create()
$ps.Runspace = $runspace
$ps.AddScript($workScript) | Out-Null
$handle = $ps.BeginInvoke()

function Extract-FunctionBody($scriptText, $funcName) {
    $pat = "(?s)function $funcName \{(?<body>.*?)^\}"
    if ($scriptText -match $pat) { return $matches.body } else { return $null }
}

$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(150)
$timer.Add_Tick({
    $StatusText.Text = $shared.message
    $Progress.Value = $shared.progress
    if (-not $shared.done) { return }

    $timer.Stop()
    if ($shared.failed) {
        $StatusText.Foreground = "#ef4444"
        $StatusText.Text = "Error: " + $shared.error
        $LogsBtn.Visibility = "Visible"
        $CloseBtn.Visibility = "Visible"
    } elseif ($shared.started) {
        $Progress.Value = 100
        $StatusText.Foreground = "#22c55e"
        $StopBtn.Visibility = "Visible"
    }
})
$timer.Start()

$StopBtn.Add_Click({
    $StatusText.Foreground = "#cfcfcf"
    $StatusText.Text = "Deteniendo contenedores..."
    $Window.Dispatcher.Invoke([Action]{}, "Background") | Out-Null
    Set-Location -LiteralPath $RepoRoot
    docker compose stop 2>&1 | Out-Null
    $Window.Close()
})

$CloseBtn.Add_Click({ $Window.Close() })

$LogsBtn.Add_Click({
    Set-Location -LiteralPath $RepoRoot
    Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$RepoRoot'; docker compose logs odysseus --tail 100"
})

$Window.Add_Closing({
    $timer.Stop()
    try { if ($handle -and -not $handle.IsCompleted) { $ps.Stop() } } catch {}
    try { $runspace.Close() } catch {}
})

[void]$Window.ShowDialog()