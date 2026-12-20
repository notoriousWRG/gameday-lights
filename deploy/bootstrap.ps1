# Install or update Gameday Lights on Windows, for the current user (no administrator needed).
# Safe to rerun: running it again updates to the latest release.
#
#   irm https://github.com/notoriousWRG/gameday-lights/releases/latest/download/bootstrap.ps1 | iex
#
# To pass options, run it as a script block:
#   & ([scriptblock]::Create((irm https://github.com/notoriousWRG/gameday-lights/releases/latest/download/bootstrap.ps1))) -Version v0.2.0
#
# Options:
#   -Version vX.Y.Z   install that release instead of the latest
#   -NoService        install the program only; do not set it to start at logon
#   -Force            update even while a game is being watched (a restart skips scores)
#   -Uninstall        stop and remove the task and the program (your data folder is kept)
#   -Purge            with -Uninstall: also delete the data folder
#   -DryRun           print what would happen; change nothing
#
# For testing: $env:GAMEDAY_WHEEL = <path or URL of a wheel> installs that instead of a release.
#
# Keep this file plain ASCII: Windows PowerShell 5.1 reads it in the local code page.
param(
    [string]$Version = "",
    [switch]$NoService,
    [switch]$Force,
    [switch]$Uninstall,
    [switch]$Purge,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version 2.0
# Windows PowerShell 5.1 defaults to old TLS versions that GitHub refuses.
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }

$Repo = "notoriousWRG/gameday-lights"
$TaskName = "Gameday Lights"
$Port = 8787

function Step($text) { Write-Host ""; Write-Host "==> $text" }
function Note($text) { Write-Host "    $text" }
function Die($text) { throw "ERROR: $text" }

function Get-DataDir {
    if ($env:GAMEDAY_HOME) { return $env:GAMEDAY_HOME }
    $base = $env:LOCALAPPDATA
    if (-not $base) { $base = Join-Path $env:USERPROFILE "AppData\Local" }
    return (Join-Path $base "gameday-lights")
}

# Is a game being watched right now? A restart skips any score that lands while it is down.
function Test-GameInProgress {
    try {
        $status = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/api/status" -TimeoutSec 3 -UseBasicParsing
        return (@($status.watching).Count -gt 0)
    } catch { return $false }
}

function Get-LatestTag {
    $r = Invoke-WebRequest -Uri "https://github.com/$Repo/releases/latest" -Method Head -UseBasicParsing
    # the address after redirects: Windows PowerShell 5.1 and PowerShell 7 expose it differently
    if ($r.BaseResponse.PSObject.Properties.Name -contains "ResponseUri") { $url = $r.BaseResponse.ResponseUri.AbsoluteUri }
    else { $url = $r.BaseResponse.RequestMessage.RequestUri.AbsoluteUri }
    $tag = $url.TrimEnd("/").Split("/")[-1]
    if ($tag -notmatch "^v\d") { Die "could not find the latest release on github.com/$Repo" }
    return $tag
}

# Single quotes inside a PowerShell single-quoted string are doubled.
function Quote($text) { return "'" + ($text -replace "'", "''") + "'" }

# What the task runs: a hidden PowerShell that starts the program and appends its output to a log.
function Get-TaskArgument($bin, $log, $dataDir) {
    $extra = ""
    if ($env:GAMEDAY_HOME) { $extra = " --data-dir " + (Quote $dataDir) }
    $inner = "& " + (Quote $bin) + $extra + " run *>> " + (Quote $log)
    return "-NoProfile -NonInteractive -WindowStyle Hidden -Command `"$inner`""
}

# Shown whenever a download or a freshly written program file is missing.
$AvHint = "Your antivirus may have blocked or removed it. Open Windows Security > Virus & threat protection > Protection history, allow the item, and rerun. To list recent detections: Get-MpThreatDetection | Select-Object -First 5"

# A missing or empty file after a download or install usually means antivirus took it.
function Test-FileThere($path, $what) {
    if (-not (Test-Path $path) -or ((Get-Item $path).Length -eq 0)) { Die "$what is missing or empty after it was written: $path. $AvHint" }
}

# Run a program, show its output (and keep it in the install log), never throw on its stderr lines.
# Check $LASTEXITCODE afterwards.
function Invoke-Native {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $cmd = $args[0]
    $rest = @($args[1..($args.Count - 1)])
    try { & $cmd @rest 2>&1 | ForEach-Object { Write-Host "$_" } }
    finally { $ErrorActionPreference = $prev }
}

function Stop-GamedayTask {
    $task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    if ($task) { Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue }
    # a copy started by hand, or one the task left behind, would lock the program file
    Get-Process -Name "gameday-lights" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

if ([Environment]::OSVersion.Platform -ne "Win32NT") { Die "this installer is for Windows (macOS and Linux have bootstrap.sh)" }
$dataDir = Get-DataDir
$log = Join-Path $dataDir "gameday-lights.log"
$env:Path = "$env:USERPROFILE\.local\bin;$env:USERPROFILE\.cargo\bin;$env:Path"

# Keep a copy of everything printed, so a problem can be diagnosed even if the window closes.
$installLog = Join-Path ([IO.Path]::GetTempPath()) "gameday-install.log"
$transcribing = $false
if (-not $DryRun) {
    try { Start-Transcript -Path $installLog -Force | Out-Null; $transcribing = $true } catch { }
}

# The whole run is inside this try (not re-indented, to keep the file easy to compare).
try {

# ---- uninstall ---------------------------------------------------------------------------
if ($Uninstall) {
    Step "Removing the task"
    if ($DryRun) { Note "[dry-run] stop and remove the '$TaskName' task" }
    else {
        Stop-GamedayTask
        if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
            Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
            Note "removed the '$TaskName' task"
        } else { Note "no task named '$TaskName'" }
    }
    Step "Removing the program"
    if (Get-Command uv -ErrorAction SilentlyContinue) {
        if ($DryRun) { Note "[dry-run] uv tool uninstall gameday-lights" }
        else {
            & uv tool uninstall gameday-lights
            if ($LASTEXITCODE -ne 0) { Note "nothing to remove" }
            # a handled failure must not leave the script reporting a failing exit code
            $global:LASTEXITCODE = 0
        }
    } else { Note "uv not found; nothing to remove" }
    if ($Purge) {
        if ($DryRun) { Note "[dry-run] would delete $dataDir" }
        elseif (Test-Path $dataDir) { Remove-Item -Recurse -Force $dataDir; Note "deleted $dataDir" }
    } else {
        Note "Your settings and history were kept. To delete them too, rerun with -Uninstall -Purge or delete the folder:"
        Note "  $dataDir"
    }
    return
}

# ---- install / update --------------------------------------------------------------------
Step "Checking this computer"
Note "system: Windows, PowerShell $($PSVersionTable.PSVersion)"
if (-not $DryRun -and -not $NoService -and -not $Force -and (Test-GameInProgress)) {
    Die "a game is being watched right now, and updating restarts the app (a score during the restart would not light). Run again after the game, or add -Force."
}

Step "uv (installs and runs the program)"
if (Get-Command uv -ErrorAction SilentlyContinue) { Note "found $(& uv --version)" }
elseif ($DryRun) { Note "[dry-run] would install uv from https://astral.sh/uv/install.ps1" }
else {
    # Run uv's installer in its own PowerShell process, never piped into Invoke-Expression: it calls `exit 1` on any
    # error, and there that closes THIS window before the message can be read.
    $uvInstaller = Join-Path ([IO.Path]::GetTempPath()) "gameday-uv-install.ps1"
    try { Invoke-WebRequest -Uri "https://astral.sh/uv/install.ps1" -OutFile $uvInstaller -UseBasicParsing }
    catch { Die "could not download the uv installer from astral.sh ($($_.Exception.Message)). Check the internet connection, a proxy or VPN, or antivirus/web filtering." }
    Test-FileThere $uvInstaller "the uv installer"
    Invoke-Native powershell.exe -NoProfile -ExecutionPolicy Bypass -File $uvInstaller
    $uvExit = $LASTEXITCODE
    Remove-Item $uvInstaller -ErrorAction SilentlyContinue
    if ($uvExit -ne 0) { Die "the uv installer failed (see the messages above). If an antivirus is involved: $AvHint. Or install uv yourself (winget install astral-sh.uv, or https://docs.astral.sh/uv/getting-started/installation/) and rerun this." }
    $env:Path = "$env:USERPROFILE\.local\bin;$env:USERPROFILE\.cargo\bin;$env:Path"
    if (-not (Get-Command uv -ErrorAction SilentlyContinue)) { Die "uv installed but not found on PATH (an antivirus may have removed it); open a new PowerShell window and rerun. $AvHint" }
}

Step "Finding the release"
if ($env:GAMEDAY_WHEEL) {
    if ($env:GAMEDAY_WHEEL -match "^(https?|file)://") { $spec = $env:GAMEDAY_WHEEL }
    else { $spec = ([Uri](Resolve-Path $env:GAMEDAY_WHEEL).Path).AbsoluteUri }
    Note "using $spec"
} else {
    $tag = $Version
    if (-not $tag) { if ($DryRun) { $tag = "vLATEST" } else { $tag = Get-LatestTag } }
    if ($tag -notmatch "^v[0-9A-Za-z]") { Die "version must look like v0.2.0 (got '$tag')" }
    $spec = "https://github.com/$Repo/releases/download/$tag/gameday_lights-$($tag.Substring(1))-py3-none-any.whl"
    Note "release $tag"
}

Step "Installing the program"
if (-not $DryRun) { Stop-GamedayTask }
if ($DryRun) { Note "[dry-run] uv tool install --force --python 3.12 `"gameday-lights @ $spec`"" }
else {
    Invoke-Native uv tool install --force --python 3.12 "gameday-lights @ $spec"
    if ($LASTEXITCODE -ne 0) { Die "uv could not install the program (see the messages above). If it says access denied or the file is in use, an antivirus may be scanning it: wait a minute and rerun. $AvHint" }
}
if ($DryRun) { $bin = Join-Path $env:USERPROFILE ".local\bin\gameday-lights.exe" }
else {
    $bin = Join-Path (& uv tool dir --bin) "gameday-lights.exe"
    Test-FileThere $bin "the gameday-lights program"
    Note "installed: $(& $bin --version)"
}

Step "Creating your settings"
if ($DryRun) { Note "[dry-run] $bin init" }
else { & $bin init; if ($LASTEXITCODE -ne 0) { Die "init failed (see the messages above)" } }

if ($NoService) {
    Step "Skipping the task (-NoService)"
    Note "Start it yourself with: $bin run"
    return
}

Step "Setting it to start when you log in"
$arg = Get-TaskArgument $bin $log $dataDir
if ($DryRun) {
    Note "[dry-run] would register the '$TaskName' task for $env:USERDOMAIN\$env:USERNAME:"
    Write-Host "----- begin service file -----"
    Write-Host "powershell.exe $arg"
    Write-Host "----- end service file -----"
} else {
    New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
    $user = "$env:USERDOMAIN\$env:USERNAME"
    $action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $arg
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
    $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
        -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) `
        -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1)
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal `
        -Settings $settings -Description "Gameday Lights: flashes a bulb when your team scores" -Force | Out-Null
    Start-ScheduledTask -TaskName $TaskName
    Note "registered the '$TaskName' task (log: $log)"
}

Step "Checking it started"
if ($DryRun) { Note "[dry-run] done; nothing was changed"; return }
Note "If Windows asks whether to allow it on your network, choose Private networks and click Allow."
for ($i = 0; $i -lt 20; $i++) {
    try {
        Invoke-WebRequest -Uri "http://127.0.0.1:$Port/" -TimeoutSec 2 -UseBasicParsing | Out-Null
        Note "running: opening http://127.0.0.1:$Port/ in your browser"
        Note "to check this computer any time:  & `"$bin`" doctor"
        Start-Process "http://127.0.0.1:$Port/"
        return
    } catch { Start-Sleep -Seconds 1 }
}
Note "not answering yet. Check:  & `"$bin`" doctor"
Note "log: $log"
throw "ERROR: Gameday Lights did not start answering on port $Port"

} catch {
    Write-Host ""
    Write-Host "Install failed: $($_.Exception.Message)"
    if ($transcribing) { Write-Host "A log of this run is at: $installLog (send it along if you ask for help)" }
    throw
} finally {
    if ($transcribing) { try { Stop-Transcript | Out-Null } catch { } }
}
