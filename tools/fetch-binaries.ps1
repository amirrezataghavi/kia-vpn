# Downloads the third-party binaries that are too big (and not ours) to keep in git.
# Run from the repository root:  powershell -ExecutionPolicy Bypass -File tools\fetch-binaries.ps1
$ErrorActionPreference = 'Stop'
$SingBox = '1.14.7'                       # sing-box release used by the app
$root = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path $env:TEMP 'kia-vpn-fetch'
New-Item -ItemType Directory -Force $tmp | Out-Null

function Get-SingBox($asset, $target, $exeName) {
  $url = "https://github.com/SagerNet/sing-box/releases/download/v$SingBox/$asset"
  $file = Join-Path $tmp $asset
  Write-Host "downloading $asset ..."
  Invoke-WebRequest $url -OutFile $file
  $dir = Join-Path $tmp ($asset -replace '\.(tar\.gz|zip)$', '')
  New-Item -ItemType Directory -Force $dir | Out-Null
  if ($asset.EndsWith('.zip')) { Expand-Archive $file $dir -Force } else { tar -xzf $file -C $dir }
  $bin = Get-ChildItem $dir -Recurse -Filter $exeName | Select-Object -First 1
  New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
  Copy-Item $bin.FullName $target -Force
  Write-Host "  -> $target"
}

# Android: the sing-box core ships inside the APK as a native "library" so Android lets the app run it
Get-SingBox "sing-box-$SingBox-android-arm64.tar.gz" (Join-Path $root 'app\android\app\src\main\jniLibs\arm64-v8a\libsingbox.so') 'sing-box'
Get-SingBox "sing-box-$SingBox-android-arm.tar.gz"   (Join-Path $root 'app\android\app\src\main\jniLibs\armeabi-v7a\libsingbox.so') 'sing-box'

# Windows: copied next to the app at packaging time (see docs\BUILD.md)
Get-SingBox "sing-box-$SingBox-windows-amd64.zip" (Join-Path $root 'app\dist\stage_win\core\sing-box.exe') 'sing-box.exe'

Write-Host @'

Two files you must provide yourself (see docs\BUILD.md):
  app\android\app\libs\openvpn.aar               the ics-openvpn library built as an AAR (https://github.com/schwabe/ics-openvpn)
  app\installer\deps\OpenVPN-2.7.10-I001-amd64.msi   official OpenVPN Community installer (https://openvpn.net/community-downloads/)
'@
