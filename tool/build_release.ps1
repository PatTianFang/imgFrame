param(
  [string]$Flutter = "D:\Flutter\flutter\bin\flutter.bat",
  [string]$AndroidSdk = "",
  [string]$JavaHome = "",
  [switch]$BuildWeb,
  [switch]$SkipAnalyze,
  [switch]$SkipTests,
  [switch]$SkipPubGet
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo

function Read-LocalProperty([string]$Name) {
  $localProperties = Join-Path $repo "android\local.properties"
  if (!(Test-Path $localProperties)) {
    return ""
  }

  $line = Get-Content -Encoding UTF8 $localProperties |
    Where-Object { $_ -match "^$([regex]::Escape($Name))=" } |
    Select-Object -First 1

  if (!$line) {
    return ""
  }

  return ($line -replace "^$([regex]::Escape($Name))=", "") -replace "\\\\", "\"
}

function Find-ProjectJdk {
  $jdkRoot = Join-Path $repo ".tools\jdk"
  if (!(Test-Path $jdkRoot)) {
    return ""
  }

  $jdk = Get-ChildItem -Path $jdkRoot -Directory |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

  if ($jdk) {
    return $jdk.FullName
  }

  return ""
}

function Use-PathIfExists([string]$Path, [string]$Label) {
  if (!$Path -or !(Test-Path $Path)) {
    throw "$Label does not exist: $Path"
  }

  return (Resolve-Path $Path).Path
}

$Flutter = Use-PathIfExists $Flutter "Flutter"
$AndroidSdk = if ($AndroidSdk) { $AndroidSdk } else { Read-LocalProperty "sdk.dir" }
if (!$AndroidSdk -and $env:ANDROID_HOME) {
  $AndroidSdk = $env:ANDROID_HOME
}
if (!$AndroidSdk -and $env:ANDROID_SDK_ROOT) {
  $AndroidSdk = $env:ANDROID_SDK_ROOT
}
if (!$AndroidSdk) {
  throw "Android SDK was not found. Set android/local.properties sdk.dir or pass -AndroidSdk."
}
$JavaHome = if ($JavaHome) { $JavaHome } else { Find-ProjectJdk }
if (!$JavaHome -and $env:JAVA_HOME) {
  $JavaHome = $env:JAVA_HOME
}

if ($AndroidSdk) {
  $AndroidSdk = Use-PathIfExists $AndroidSdk "Android SDK"
  $env:ANDROID_HOME = $AndroidSdk
  $env:ANDROID_SDK_ROOT = $AndroidSdk
}

if ($JavaHome) {
  $JavaHome = Use-PathIfExists $JavaHome "JAVA_HOME"
  $env:JAVA_HOME = $JavaHome
  $env:Path = "$JavaHome\bin;$env:Path"
}

$env:FLUTTER_SUPPRESS_ANALYTICS = "true"
$env:PUB_CACHE = Join-Path $repo ".tools\pub-cache"

Write-Host "Flutter: $Flutter"
Write-Host "Android SDK: $env:ANDROID_HOME"
Write-Host "JAVA_HOME: $env:JAVA_HOME"
Write-Host "PUB_CACHE: $env:PUB_CACHE"

if (!$SkipPubGet) {
  & $Flutter --suppress-analytics --no-version-check pub get
}
if (!$SkipAnalyze) {
  & $Flutter --suppress-analytics --no-version-check analyze
}
if (!$SkipTests) {
  & $Flutter --suppress-analytics --no-version-check test --no-pub
}

if ($BuildWeb) {
  & $Flutter --suppress-analytics --no-version-check build web --release
}

& $Flutter --suppress-analytics --no-version-check build windows --release
& $Flutter --suppress-analytics --no-version-check build apk --release

$dist = Join-Path $repo "dist"
$windowsRelease = Join-Path $repo "build\windows\x64\runner\Release"
$apk = Join-Path $repo "build\app\outputs\flutter-apk\app-release.apk"
$windowsZip = Join-Path $dist "imgFrame-windows-x64.zip"
$androidApk = Join-Path $dist "imgFrame-android-release.apk"

New-Item -ItemType Directory -Force -Path $dist | Out-Null
Copy-Item -LiteralPath $apk -Destination $androidApk -Force
Compress-Archive -Path (Join-Path $windowsRelease "*") -DestinationPath $windowsZip -Force

if ($BuildWeb) {
  $webZip = Join-Path $dist "imgFrame-web.zip"
  Compress-Archive -Path (Join-Path $repo "build\web\*") -DestinationPath $webZip -Force
  Write-Host "Web: $webZip"
}

Write-Host "Android: $androidApk"
Write-Host "Windows: $windowsZip"
