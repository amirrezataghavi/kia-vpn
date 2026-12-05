# Creates a desktop shortcut "Chrome - Kia VPN" that opens Chrome with the extension loaded, and starts it.
param([string]$Root)
$ext = Join-Path $Root 'dist\chrome'
$chrome = $null
foreach ($p in @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
                 "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
                 "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe")) {
  if (Test-Path $p) { $chrome = $p; break }
}
if (-not $chrome) { Write-Host 'Chrome was not found. Install Google Chrome first.'; exit 1 }
$args = "--disable-features=DisableLoadExtensionCommandLineSwitch --load-extension=`"$ext`""
$desktop = [Environment]::GetFolderPath('Desktop')
$sh = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $desktop 'Chrome - Kia VPN.lnk'))
$sh.TargetPath = $chrome
$sh.Arguments = $args
$sh.IconLocation = "$chrome,0"
$sh.Save()
$running = Get-Process chrome -ErrorAction SilentlyContinue
if ($running) {
  Write-Host 'Chrome is open now. Close ALL Chrome windows, then open "Chrome - Kia VPN" from the desktop.'
} else {
  Start-Process $chrome -ArgumentList $args
}
