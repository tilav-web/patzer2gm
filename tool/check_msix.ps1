# Do'kon paketini imzosiz o'rnatib, ochib, o'chirib ko'radi. Windows'da
# "Developer Mode" yoqilgan bo'lishi kerak, GitHub mashinasida skript o'zi yoqadi.
param([Parameter(Mandatory)][string]$Package)
$ErrorActionPreference = 'Stop'

if ($env:GITHUB_ACTIONS) {
  $key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'
  if (-not (Test-Path $key)) { New-Item $key -Force | Out-Null }
  Set-ItemProperty $key AllowDevelopmentWithoutDevLicense 1 -Type DWord
}

$folder = Join-Path ([IO.Path]::GetTempPath()) "patzer2gm-msix-$PID"
[IO.Compression.ZipFile]::ExtractToDirectory((Resolve-Path $Package), $folder)
$name = ([xml](Get-Content "$folder\AppxManifest.xml")).Package.Identity.Name
if (Get-AppxPackage $name) { throw "$name allaqachon o'rnatilgan" }

try {
  foreach ($file in 'patzer2gm.exe', 'stockfish.exe', 'Stockfish-LICENSE.txt', 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
    if (-not (Test-Path "$folder\$file")) { throw "$file yo'q" }
  }
  Add-AppxPackage -Register "$folder\AppxManifest.xml"
  $app = Get-AppxPackage $name
  $id = (Get-AppxPackageManifest $app).Package.Applications.Application.Id
  Start-Process "shell:AppsFolder\$($app.PackageFamilyName)!$id"
  Start-Sleep 12
  $running = Get-Process patzer2gm -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -like "$folder\*" }
  if (-not $running) { throw 'Ilova ochilmadi yoki yopilib qoldi' }
  "{0} {1}: ochildi, {2:N0} MB" -f $name, $app.Version, ((Get-Item $Package).Length / 1MB)
} finally {
  Get-Process patzer2gm, stockfish -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -like "$folder\*" } | Stop-Process -Force
  Start-Sleep 2
  Get-AppxPackage $name | Remove-AppxPackage
  Remove-Item $folder -Recurse -Force
}
