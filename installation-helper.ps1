<#
    Quantivo POS - Installation Helper (Windows 10/11)

    Installs everything the app needs and sets the app up:
      1. Visual C++ runtimes, Git, WampServer (Apache + PHP + MySQL), wkhtmltopdf (PDFs), Node.js (optional)
      2. Composer (official installer, signature-checked)
      3. Enables the PHP extensions the app needs
      4. Gets the code into C:\wamp64\www\pos-system (clones it if needed)
      5. composer install, .env, app key, database, migrations + seed data, storage link

    Safe to run again: every step checks whether it is already done.
    Usually started by double-clicking install.bat.

    Options:
      -SkipNode       don't install Node.js (only needed to rebuild CSS/JS)
      -BuildAssets    run "npm ci" + "npm run build" at the end
      -RepoUrl <url>  repository to clone if the code isn't there yet
#>
param(
    [switch]$SkipNode,
    [switch]$BuildAssets,
    [string]$RepoUrl = 'https://github.com/TariqGit9/pos-system.git'
)

$ErrorActionPreference = 'Stop'
$WampRoot   = 'C:\wamp64'
$AppDir     = Join-Path $WampRoot 'www\pos-system'   # .htaccess expects exactly this folder
$AppUrl     = 'http://localhost/pos-system'
$DbName     = 'pos_system'
$Wkhtml     = 'C:\Program Files\wkhtmltopdf\bin\wkhtmltopdf.exe'

function Write-Step($text) { Write-Host ''; Write-Host "==> $text" -ForegroundColor Cyan }
function Write-Ok($text)   { Write-Host "    [ok] $text" -ForegroundColor Green }
function Write-Warn($text) { Write-Host "    [!]  $text" -ForegroundColor Yellow }
function Stop-Install($text) {
    Write-Host ''; Write-Host "INSTALL STOPPED: $text" -ForegroundColor Red
    Read-Host 'Press Enter to close'
    exit 1
}

# --- 0. Run as administrator (needed for installers, services and the storage symlink) ---
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host 'Asking for administrator rights...' -ForegroundColor Yellow
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    if ($SkipNode)    { $argList += '-SkipNode' }
    if ($BuildAssets) { $argList += '-BuildAssets' }
    $argList += @('-RepoUrl', $RepoUrl)
    Start-Process powershell.exe -Verb RunAs -ArgumentList $argList
    exit
}

function Update-SessionPath {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}

function Install-WingetPackage($id, $name) {
    $listed = winget list --id $id -e --accept-source-agreements 2>$null | Out-String
    if ($listed -match [regex]::Escape($id)) { Write-Ok "$name already installed"; return }
    Write-Host "    installing $name ..."
    winget install --id $id -e --silent --accept-package-agreements --accept-source-agreements
    # 0 = installed; -1978335189 = already installed / no newer version
    if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189) {
        Write-Warn "${name}: winget exit code $LASTEXITCODE - see INSTALLATION.md for the manual download link"
    } else { Write-Ok "$name installed" }
}

# --- 1. Prerequisite software via winget ---
Write-Step 'Installing required software (this can take a while)'
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Stop-Install "winget (App Installer) is missing. Install 'App Installer' from the Microsoft Store, then run this again."
}
Install-WingetPackage 'Microsoft.VCRedist.2015+.x64' 'Visual C++ runtime (x64)'
Install-WingetPackage 'Microsoft.VCRedist.2015+.x86' 'Visual C++ runtime (x86)'
Install-WingetPackage 'Git.Git' 'Git'
if (Test-Path "$WampRoot\wampmanager.exe") { Write-Ok 'WampServer already installed' }
else { Install-WingetPackage 'Wampserver.Wampserver' 'WampServer' }
if (Test-Path $Wkhtml) { Write-Ok 'wkhtmltopdf already installed' }
else { Install-WingetPackage 'wkhtmltopdf.wkhtmltox' 'wkhtmltopdf (PDF receipts and invoices)' }
if (-not $SkipNode) { Install-WingetPackage 'OpenJS.NodeJS.LTS' 'Node.js LTS' }
Update-SessionPath

if (-not (Test-Path "$WampRoot\bin\php")) {
    Stop-Install "WampServer was not found in $WampRoot. Install it manually (see INSTALLATION.md), then run this again."
}

# --- 2. Locate WAMP's PHP (newest 8.1+) and MySQL ---
Write-Step 'Finding PHP and MySQL inside WampServer'
# Laravel 10 supports PHP 8.1 - 8.3 (8.4 works but prints deprecation warnings), so prefer the newest 8.1 - 8.3.
$phpDirs = Get-ChildItem "$WampRoot\bin\php" -Directory | Where-Object { $_.Name -match '^php(\d+)\.(\d+)\.(\d+)$' } |
    Sort-Object { [version]($_.Name -replace '^php', '') } -Descending
$phpDir = $phpDirs | Where-Object { $v = [version]($_.Name -replace '^php', ''); $v -ge [version]'8.1.0' -and $v -lt [version]'8.4.0' } | Select-Object -First 1
if (-not $phpDir) { $phpDir = $phpDirs | Where-Object { $v = [version]($_.Name -replace '^php', ''); $v -ge [version]'8.1.0' -and $v -lt [version]'8.5.0' } | Select-Object -First 1 }
if (-not $phpDir) { Stop-Install 'No PHP 8.1 - 8.4 found in WampServer. Add one from the WampServer menu (PHP > Version).' }
$php = Join-Path $phpDir.FullName 'php.exe'
Write-Ok "PHP: $php"
$mysqlBin = Get-ChildItem "$WampRoot\bin\mysql" -Directory | Sort-Object Name -Descending | Select-Object -First 1
if (-not $mysqlBin) { Stop-Install 'MySQL not found in WampServer.' }
$mysql = Join-Path $mysqlBin.FullName 'bin\mysql.exe'
Write-Ok "MySQL: $mysql"

# --- 3. PHP extensions (CLI php.ini and Apache's phpForApache.ini) ---
Write-Step 'Enabling PHP extensions'
$extensions = 'curl', 'exif', 'fileinfo', 'gd', 'mbstring', 'openssl', 'pdo_mysql', 'zip'
foreach ($ini in @((Join-Path $phpDir.FullName 'php.ini'), (Join-Path $phpDir.FullName 'phpForApache.ini'))) {
    if (-not (Test-Path $ini)) { continue }
    $text = [IO.File]::ReadAllText($ini)
    $changed = $false
    foreach ($ext in $extensions) {
        $pattern = "(?m)^\s*;\s*(extension\s*=\s*(php_)?$ext(\.dll)?)\s*$"
        if ($text -match $pattern) { $text = [regex]::Replace($text, $pattern, '$1'); $changed = $true }
    }
    if ($changed) { [IO.File]::WriteAllText($ini, $text); $script:iniChanged = $true; Write-Ok "updated $(Split-Path $ini -Leaf)" }
}
$loaded = (& $php -m) -join ' '
$missing = $extensions | Where-Object { $loaded -notmatch "(?i)\b$_\b" }
if ($missing) { Write-Warn "Not loaded in PHP CLI: $($missing -join ', '). Enable them from the WampServer menu (PHP > PHP extensions)." }
else { Write-Ok 'all required extensions are loaded' }

# --- 4. Composer ---
Write-Step 'Installing Composer'
$composerDir = 'C:\ProgramData\ComposerSetup\bin'
$composerPhar = Join-Path $composerDir 'composer.phar'
if ((Get-Command composer -ErrorAction SilentlyContinue) -or (Test-Path $composerPhar)) { Write-Ok 'Composer already installed' }
else {
    New-Item -ItemType Directory -Force -Path $composerDir | Out-Null
    $setup = Join-Path $env:TEMP 'composer-setup.php'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest 'https://getcomposer.org/installer' -OutFile $setup -UseBasicParsing
    $expected = (Invoke-WebRequest 'https://composer.github.io/installer.sig' -UseBasicParsing).Content.Trim()
    $actual = (Get-FileHash $setup -Algorithm SHA384).Hash.ToLower()
    if ($actual -ne $expected) { Remove-Item $setup; Stop-Install 'Composer installer signature mismatch - download aborted.' }
    & $php $setup --quiet --install-dir="$composerDir" --filename=composer.phar
    Remove-Item $setup
    Set-Content -Path (Join-Path $composerDir 'composer.bat') -Value "@`"$php`" `"%~dp0composer.phar`" %*" -Encoding Ascii
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    if ($machinePath -notlike "*$composerDir*") { [Environment]::SetEnvironmentVariable('Path', "$machinePath;$composerDir", 'Machine') }
    Update-SessionPath
    Write-Ok 'Composer installed'
}
function Invoke-Composer { & $php $composerPhar @args; if ($LASTEXITCODE -ne 0) { throw "composer $($args -join ' ') failed" } }
if (-not (Test-Path $composerPhar)) {
    # Composer came from somewhere else (e.g. the official Windows setup); use whatever is on PATH.
    function Invoke-Composer { & composer @args; if ($LASTEXITCODE -ne 0) { throw "composer $($args -join ' ') failed" } }
}

# --- 5. Start WampServer services ---
Write-Step 'Starting Apache and MySQL'
if ($script:iniChanged) { Get-Service -Name "wampapache*" -ErrorAction SilentlyContinue | Where-Object Status -eq "Running" | Restart-Service; Write-Ok "Apache restarted to load PHP extensions" }
foreach ($svc in Get-Service -Name 'wampapache*', 'wampmysqld*' -ErrorAction SilentlyContinue) {
    if ($svc.Status -ne 'Running') { Start-Service $svc.Name; Write-Ok "started $($svc.Name)" } else { Write-Ok "$($svc.Name) running" }
}
$tries = 0
while ($true) {
    & $mysql -uroot -h127.0.0.1 -P3306 -e 'SELECT 1' *> $null
    if ($LASTEXITCODE -eq 0) { break }
    $tries++
    if ($tries -ge 3) { Stop-Install 'Cannot reach MySQL on 127.0.0.1:3306 as root with an empty password. Start WampServer (green icon) and run this again.' }
    Write-Warn 'MySQL is not answering yet. Start WampServer from the Start menu and wait for the green icon...'
    Read-Host '    Press Enter to try again'
}
Write-Ok 'MySQL is reachable'

# --- 6. Get the code ---
Write-Step "Getting the app code into $AppDir"
if (Test-Path (Join-Path $AppDir 'artisan')) { Write-Ok 'code already present' }
else {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Stop-Install 'Git is not available. Re-open this installer after Git finishes installing.' }
    if ((Test-Path $AppDir) -and (Get-ChildItem $AppDir -Force | Select-Object -First 1)) { Stop-Install "$AppDir exists but is not this app. Move it away and run again." }
    git clone $RepoUrl $AppDir
    if ($LASTEXITCODE -ne 0) { Stop-Install "git clone of $RepoUrl failed (for a private repo, sign in to GitHub when asked)." }
    Write-Ok 'cloned'
}
Set-Location $AppDir

# --- 7. App setup ---
Write-Step 'Installing PHP packages (composer install)'
Invoke-Composer install --no-interaction --prefer-dist
Write-Ok 'vendor installed'

Write-Step 'Configuring .env'
if (-not (Test-Path '.env')) { Copy-Item '.env.example' '.env'; Write-Ok '.env created from .env.example' } else { Write-Ok '.env already exists (left unchanged)' }
if ((Get-Content '.env' -Raw) -match '(?m)^APP_KEY=\s*$') { & $php artisan key:generate --force; Write-Ok 'app key generated' } else { Write-Ok 'app key already set' }

Write-Step "Creating database '$DbName'"
& $mysql -uroot -h127.0.0.1 -P3306 -e "CREATE DATABASE IF NOT EXISTS ``$DbName`` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
if ($LASTEXITCODE -ne 0) { Stop-Install 'Could not create the database.' }
$hasTables = (& $mysql -uroot -h127.0.0.1 -P3306 -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$DbName' AND table_name='migrations'").Trim()
if ($hasTables -eq '0') {
    Write-Host '    fresh database: creating tables and demo data...'
    & $php artisan migrate --seed --force
    if ($LASTEXITCODE -ne 0) { Stop-Install 'Migrations/seeding failed - see the messages above.' }
    Write-Ok 'tables created and seeded'
} else {
    & $php artisan migrate --force
    if ($LASTEXITCODE -ne 0) { Stop-Install 'Migrations failed - see the messages above.' }
    Write-Ok 'existing database updated (no demo data added)'
}

Write-Step 'Linking storage and clearing caches'
if (-not (Test-Path 'public\storage')) { & $php artisan storage:link } else { Write-Ok 'storage link exists' }
& $php artisan optimize:clear | Out-Null
Write-Ok 'caches cleared'

if ($BuildAssets) {
    Write-Step 'Building front-end assets'
    if (Get-Command npm -ErrorAction SilentlyContinue) { npm ci; npm run build; Write-Ok 'assets built' }
    else { Write-Warn 'npm not found - skipped (the committed public/build is used instead)' }
}

# --- 8. Final checks ---
Write-Step 'Checking the installation'
if (Test-Path $Wkhtml) { Write-Ok 'wkhtmltopdf found - PDF receipts will work' } else { Write-Warn "wkhtmltopdf not found at $Wkhtml - PDFs will fail until it is installed" }
try {
    $code = (Invoke-WebRequest "$AppUrl/login" -UseBasicParsing -TimeoutSec 30).StatusCode
    Write-Ok "login page answers ($code)"
} catch { Write-Warn "Could not open $AppUrl/login yet. Make sure the WampServer icon is green, then open it in your browser." }

Write-Host ''
Write-Host "Done! Open $AppUrl" -ForegroundColor Green
Write-Host 'Log in with the super admin account from database\seeders\SuperUserSeeder.php, and change its password.' -ForegroundColor Green
Start-Process $AppUrl
Read-Host 'Press Enter to close'
