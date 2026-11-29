# Installs the prebuilt Adiga framework from this bundle on Windows (x64).
#
# Run it from the unzipped bundle folder:
#   powershell -ExecutionPolicy Bypass -File install.ps1
#
# It copies the bundle to ~\.adiga (or -Prefix), sets ADIGA_HOME for your user, and adds the bin and runtime folders to
# your user PATH. Open a new terminal afterwards.
#
# Apps need the Swift 6.4.2 toolchain. The script checks for it and tells you where to get it, but does not install it.

param(
    [string]$Prefix = (Join-Path $env:USERPROFILE ".adiga"),
    [switch]$NoEnvironment
)

$ErrorActionPreference = "Stop"
$bundle = $PSScriptRoot

function Write-Step([string]$text) {
    Write-Host "[install] $text"
}

# 1. The folder must be an Adiga bundle.
$required = @("bin\adiga.exe", "framework\adiga.json", "framework\lib", "framework\modules", "runtime", "docs")
foreach ($item in $required) {
    if (-not (Test-Path (Join-Path $bundle $item))) {
        throw "[install] this folder is not an Adiga bundle: $item is missing. Run the script from the unzipped bundle."
    }
}
Write-Step "bundle: $bundle"
Write-Step "installing to $Prefix"

# 2. Check for the Swift toolchain (apps need it; the Adiga command does not).
$swift = Get-Command swift -ErrorAction SilentlyContinue
if ($swift) {
    Write-Step "Swift found: $((& swift --version 2>&1 | Select-Object -First 1) -join ' ')"
} else {
    Write-Warning "Swift is not installed. Apps built with Adiga need the Swift 6.4.2 toolchain: https://www.swift.org/install/windows/"
}

# 3. Copy the bundle. Existing Adiga folders are replaced; other files in the prefix are left alone.
try {
    New-Item -ItemType Directory -Force -Path $Prefix | Out-Null
    foreach ($name in @("bin", "runtime", "framework", "docs")) {
        $target = Join-Path $Prefix $name
        if (Test-Path $target) { Remove-Item -Recurse -Force $target }
        Copy-Item -Recurse -Force (Join-Path $bundle $name) $target
    }
    foreach ($file in @("README.md", "LICENSE", "NOTICE", "THIRD_PARTY_LICENSES.md", "VERSION.txt")) {
        $source = Join-Path $bundle $file
        if (Test-Path $source) { Copy-Item -Force $source $Prefix }
    }
} catch {
    throw "[install] could not copy to $Prefix ($($_.Exception.Message)). Choose another folder with -Prefix."
}
Write-Step "copied bin, runtime, framework, docs and the licences"

# 4. The user's environment: ADIGA_HOME, and the bin and runtime folders on PATH.
if ($NoEnvironment) {
    Write-Step "environment not changed (-NoEnvironment)"
} else {
    [Environment]::SetEnvironmentVariable("ADIGA_HOME", $Prefix, "User")
    $folders = @((Join-Path $Prefix "bin"), (Join-Path $Prefix "runtime"))
    $current = [Environment]::GetEnvironmentVariable("Path", "User")
    $entries = @($current -split ";" | Where-Object { $_ })
    $known = $entries | ForEach-Object { $_.TrimEnd("\").ToLower() }
    foreach ($folder in $folders) {
        if ($known -notcontains $folder.TrimEnd("\").ToLower()) {
            $entries += $folder
            Write-Step "added $folder to your PATH"
        }
    }
    [Environment]::SetEnvironmentVariable("Path", ($entries -join ";"), "User")
    Write-Step "set ADIGA_HOME to $Prefix"
}

# 5. Check the command.
$adiga = Join-Path $Prefix "bin\adiga.exe"
& $adiga help | Out-Null
if ($LASTEXITCODE -ne 0) { throw "[install] $adiga did not run" }
Write-Step "installed. Open a new terminal, then run: adiga create MyApp"
