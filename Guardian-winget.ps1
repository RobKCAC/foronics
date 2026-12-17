$ErrorActionPreference = "Stop"

# 1. Download official Guardian Browser installer directly from Meazure's CDN
$installerUrl = "https://production-archimedes-secure-browser-artifacts.s3.amazonaws.com/latest/windows/guardian-browser-x64.exe"
$installerPath = "$env:TEMP\guardian-browser-x64.exe"

Write-Output "Downloading Guardian Browser..."
Invoke-WebRequest -Uri $installerUrl -OutFile $installerPath -UseBasicParsing

# 2. Run the installer silently (try /allusers /S first, and let it extract)
Write-Output "Running installer..."
$process = Start-Process -FilePath $installerPath -ArgumentList "/allusers /S" -Wait -PassThru

# 3. Locate where the installer extracted Guardian Browser
#    (When run as SYSTEM, per-user Electron apps land in systemprofile\AppData\Local\Programs)
$possiblePaths = @(
    "C:\Program Files\Guardian Browser",
    "C:\Program Files\guardian-browser",
    "$env:LOCALAPPDATA\Programs\guardian-browser",
    "$env:LOCALAPPDATA\Programs\Guardian Browser",
    "C:\Windows\System32\config\systemprofile\AppData\Local\Programs\guardian-browser",
    "C:\Windows\System32\config\systemprofile\AppData\Local\Programs\Guardian Browser"
)

$sourceDir = $possiblePaths | Where-Object { Test-Path "$_\Guardian Browser.exe" } | Select-Object -First 1

if (-not $sourceDir) {
    Write-Error "Could not locate installed Guardian Browser.exe in expected paths."
    exit 1
}

Write-Output "Found installation at: $sourceDir"

# 4. Copy to C:\Program Files\Guardian Browser so ALL users have access
$targetDir = "C:\Program Files\Guardian Browser"
if ($sourceDir -ne $targetDir) {
    Write-Output "Copying application to $targetDir for all users..."
    if (-not (Test-Path $targetDir)) {
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    }
    Copy-Item -Path "$sourceDir\*" -Destination $targetDir -Recurse -Force
}

$exePath = "$targetDir\Guardian Browser.exe"

# 5. Create All-Users Start Menu & Public Desktop Shortcuts
$wshShell = New-Object -ComObject WScript.Shell

$startMenuShortcut = $wshShell.CreateShortcut("C:\ProgramData\Microsoft\Windows\Start Menu\Programs\Guardian Browser.lnk")
$startMenuShortcut.TargetPath = $exePath
$startMenuShortcut.WorkingDirectory = $targetDir
$startMenuShortcut.Description = "Meazure Guardian Secure Proctoring Browser"
$startMenuShortcut.Save()

$desktopShortcut = $wshShell.CreateShortcut("C:\Users\Public\Desktop\Guardian Browser.lnk")
$desktopShortcut.TargetPath = $exePath
$desktopShortcut.WorkingDirectory = $targetDir
$desktopShortcut.Description = "Meazure Guardian Secure Proctoring Browser"
$desktopShortcut.Save()

# 6. Register the 'guardian://' URL protocol machine-wide (HKLM) so web portals can launch it for any user
$protocolKey = "HKLM:\SOFTWARE\Classes\guardian"
New-Item -Path $protocolKey -Force | Out-Null
Set-ItemProperty -Path $protocolKey -Name "(Default)" -Value "URL:Guardian Browser Protocol"
Set-ItemProperty -Path $protocolKey -Name "URL Protocol" -Value ""
New-Item -Path "$protocolKey\DefaultIcon" -Force | Out-Null
Set-ItemProperty -Path "$protocolKey\DefaultIcon" -Name "(Default)" -Value "`"$exePath`",0"
New-Item -Path "$protocolKey\shell\open\command" -Force | Out-Null
Set-ItemProperty -Path "$protocolKey\shell\open\command" -Name "(Default)" -Value "`"$exePath`" `"%1`""

# Cleanup temp installer
Remove-Item $installerPath -Force -ErrorAction SilentlyContinue

Write-Output "Guardian Browser is now installed for all users at: $exePath"
