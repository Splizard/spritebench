# Prepares a new Windows machine for the benchmark, once: what every tool set
# needs whatever its versions. Invoked by run-windows.sh --setup through an
# elevated one-shot scheduled task, so the long installs survive ssh
# disconnects. The versioned tools come from setup_windows_set.sh.
$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

$ROOT = "$env:USERPROFILE\spritebench-bench"
foreach ($d in "dl", "sets", "results") {
    New-Item -ItemType Directory -Force -Path "$ROOT\$d" | Out-Null
}

function Log($msg) { Write-Output "-- $msg" }

function WingetEnsure($id, $extra) {
    $listed = winget list --id $id --accept-source-agreements 2>$null | Select-String $id
    if ($listed) { Log "$id already installed"; return }
    Log "installing $id"
    $args = @("install", "--id", $id, "-e", "--silent",
              "--accept-package-agreements", "--accept-source-agreements",
              "--disable-interactivity")
    if ($extra) { $args += $extra }
    & winget @args | Select-Object -Last 3
}

# MSVC toolchain: required by godot-cpp (scons), rust (msvc ABI), odin
# (link.exe) and swift. This is the big one (~30+ min on first install).
# Installed via the official bootstrapper: winget's --override route kept
# failing with 1602 even elevated.
if (-not (Test-Path "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC")) {
    Log "installing VS Build Tools (VC workload, takes a while)"
    Invoke-WebRequest -Uri "https://aka.ms/vs/17/release/vs_BuildTools.exe" -OutFile "$env:TEMP\vs_BuildTools.exe"
    $p = Start-Process -FilePath "$env:TEMP\vs_BuildTools.exe" -ArgumentList `
        "--quiet", "--wait", "--norestart", "--nocache", `
        "--add", "Microsoft.VisualStudio.Workload.VCTools", "--includeRecommended" `
        -Wait -PassThru
    Log "vs_BuildTools exit code: $($p.ExitCode)"
    Remove-Item "$env:TEMP\vs_BuildTools.exe" -ErrorAction SilentlyContinue
} else {
    Log "VS Build Tools already installed"
}

WingetEnsure "Rustlang.Rustup" $null
WingetEnsure "Python.Python.3.12" $null

# Refresh PATH from the registry so tools installed above resolve now.
$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
            [Environment]::GetEnvironmentVariable("Path", "User")

# The WindowsApps store stub shadows the real python on PATH; resolve the
# actual interpreter explicitly.
$python = Get-ChildItem "$env:LOCALAPPDATA\Programs\Python\Python3*\python.exe", `
                        "C:\Program Files\Python3*\python.exe" `
          -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $python) { Write-Output "!! real python not found; scons will be missing" }
else {
    Log "scons via pip ($($python.FullName))"
    & $python.FullName -m pip install --quiet scons 2>&1 | Select-Object -Last 1
    Set-Content -Path "$ROOT\python-path.txt" -Value $python.FullName -NoNewline
}

Log "mingw-w64 gcc (cgo needs a C compiler for the Go graphics.gd build)"
if (-not (Test-Path "$ROOT\mingw64\bin\gcc.exe")) {
    $url = "https://github.com/brechtsanders/winlibs_mingw/releases/download/14.2.0posix-19.1.1-12.0.0-ucrt-r2/winlibs-x86_64-posix-seh-gcc-14.2.0-mingw-w64ucrt-12.0.0-r2.zip"
    Invoke-WebRequest -Uri $url -OutFile "$env:TEMP\mingw.zip"
    Expand-Archive -Path "$env:TEMP\mingw.zip" -DestinationPath "$ROOT" -Force
    Remove-Item "$env:TEMP\mingw.zip"
}

Log "setup complete ($ROOT)"
