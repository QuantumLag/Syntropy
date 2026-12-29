# Runs Syntropy: one address serves the coordinator dashboard, the volunteer app and the API.
#   .\start.ps1             # start (needs only Python; or double-click start.cmd)
#   .\start.ps1 -Build      # rebuild the web app first, after changing it (needs Flutter)
#   .\start.ps1 -BuildApk   # rebuild the Android app first (needs Flutter and Android Studio)
#   .\start.ps1 -Public     # also reachable from anywhere, over HTTPS (needs cloudflared)
param([switch]$Build, [switch]$BuildApk, [switch]$Public)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$app = Join-Path $root "ngo_dashboard"
$py = Join-Path $root ".venv\Scripts\python.exe"
$port = 8000

# Already running? Then just open it.
try {
    if ((Invoke-RestMethod "http://localhost:$port/health" -TimeoutSec 3).status -eq "ok" -and -not ($Build -or $BuildApk -or $Public)) {
        Write-Host "Syntropy is already running. To run a newer version, close its window first." -ForegroundColor Yellow
        Start-Process "http://localhost:$port"
        exit 0
    }
} catch { }

if (-not (Test-Path $py)) {
    $version = try { python -c "import sys; print('%d.%02d' % sys.version_info[:2])" } catch { "" }
    if (-not $version -or [version]$version -lt [version]"3.11") {
        Write-Host "Syntropy needs Python 3.11 or newer. Install it from https://www.python.org/downloads/ (tick 'Add python.exe to PATH'), then start again." -ForegroundColor Red
        exit 1
    }
    Write-Host "Setting up. This takes a few minutes the first time..." -ForegroundColor Cyan
    python -m venv (Join-Path $root ".venv")
}
# Also after a git pull that changes what is needed.
$wanted = Join-Path $root "requirements.txt"
$installed = Join-Path $root ".venv\installed.txt"
if (-not (Test-Path $installed) -or (Get-FileHash $wanted).Hash -ne (Get-FileHash $installed).Hash) {
    & $py -m pip install -q --disable-pip-version-check -r $wanted
    if ($LASTEXITCODE -ne 0) { Write-Host "Installing didn't finish. Check the internet connection and start again." -ForegroundColor Red; exit 1 }
    Copy-Item $wanted $installed
}
if (-not (Test-Path (Join-Path $root ".env"))) {
    Write-Host "No Gemini key yet, so reports get basic scoring. To add one, copy .env.example to .env and fill in GEMINI_API_KEY." -ForegroundColor Yellow
}

$ip = & $py -c "import sys; sys.path.insert(0, sys.argv[1]); from app.routes.connect import _lan_ip; print(_lan_ip() or '')" $root

function Invoke-Flutter {
    # Flutter's build hooks fail when the SDK path contains a space
    # (e.g. C:\Users\First Last\flutter), so call it through the 8.3 short path.
    $flutterDir = Split-Path (Split-Path (Get-Command flutter).Source)
    $short = (New-Object -ComObject Scripting.FileSystemObject).GetFolder($flutterDir).ShortPath
    Push-Location $app
    try {
        & "$short\bin\flutter.bat" @args
        if ($LASTEXITCODE -ne 0) { throw "flutter $($args -join ' ') failed" }
    } finally { Pop-Location }
}

if ($Build) {
    Invoke-Flutter build web --no-wasm-dry-run --no-web-resources-cdn
    & $py (Join-Path $root "tools\web_app.py") pack
    Write-Host "Commit tools\web_app.zip with your changes, so others get them." -ForegroundColor Cyan
} else {
    & $py (Join-Path $root "tools\web_app.py") unpack
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

if ($BuildApk) {
    # Gradle needs Java 17+, and its sockets fail when TEMP is a shortened (~1) path.
    $jbr = "C:\Program Files\Android\Android Studio\jbr"
    if (Test-Path $jbr) { $env:JAVA_HOME = $jbr }
    $env:JAVA_TOOL_OPTIONS = "-Djdk.net.unixdomain.tmpdir=$env:PUBLIC"
    $server = if ($env:PUBLIC_URL) { $env:PUBLIC_URL } else { "http://${ip}:$port" }
    Write-Host "Android app will connect to $server (can be changed on its sign-in screen)" -ForegroundColor Cyan
    # OneDrive marks synced folders read-only, which stops Gradle replacing its old output.
    if (Test-Path (Join-Path $app "build")) { attrib -R (Join-Path $app "build\*") /S /D }
    Invoke-Flutter build apk --release --target-platform "android-arm,android-arm64" "--dart-define=API_BASE=$server"
}

$tunnel = $null
if ($Public) {
    if (-not (Get-Command cloudflared -ErrorAction SilentlyContinue)) { throw "-Public needs cloudflared." }
    $setup = & $py -c "import sys; sys.path.insert(0, sys.argv[1]); from app.services import staff; print(staff.needs_setup())" $root
    if ($setup -eq "True") {
        throw "Start without -Public first and create your account in the browser. Then nobody else can."
    }
    $log = Join-Path $root "data\tunnel.log"
    $tunnel = Start-Process cloudflared -ArgumentList "tunnel", "--url", "http://127.0.0.1:$port" -RedirectStandardError $log -WindowStyle Hidden -PassThru
    for ($i = 0; $i -lt 30 -and -not $env:PUBLIC_URL; $i++) {
        Start-Sleep 1
        $m = Select-String -Path $log -Pattern "https://[a-z0-9-]+\.trycloudflare\.com" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($m) { $env:PUBLIC_URL = $m.Matches[0].Value }
    }
    if (-not $env:PUBLIC_URL) { Stop-Process $tunnel; throw "The tunnel didn't start. See data\tunnel.log" }
}

$phone = if ($env:PUBLIC_URL) { $env:PUBLIC_URL } else { "http://${ip}:$port" }
Write-Host "This computer: http://localhost:$port" -ForegroundColor Green
if (-not $env:PUBLIC_URL) { Write-Host "On Wi-Fi without HTTPS, others on the same network could read what is sent. Use a network you trust." }
Write-Host "Phones:        $phone/get  (QR code under Settings)" -ForegroundColor Green
if (-not $env:PUBLIC_URL) {
    $rule = Get-NetFirewallRule -DisplayName "Syntropy" -ErrorAction SilentlyContinue
    if (-not $rule) {
        Write-Host "If phones can't connect, run this once in PowerShell as administrator:" -ForegroundColor Yellow
        Write-Host "  New-NetFirewallRule -DisplayName Syntropy -Direction Inbound -Protocol TCP -LocalPort $port -Action Allow -RemoteAddress LocalSubnet"
    }
}

Set-Location $root
Start-Process "http://localhost:$port"
try { & $py -m uvicorn app.main:app --host 0.0.0.0 --port $port --no-server-header }
finally { if ($tunnel) { Stop-Process $tunnel -ErrorAction SilentlyContinue } }
