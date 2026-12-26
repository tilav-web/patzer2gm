# Windows uchun rasmiy Stockfish'ni app/windows/stockfish ga yuklaydi.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$url = 'https://github.com/official-stockfish/Stockfish/releases/download/sf_19/stockfish-windows-x86-64-universal.zip'
$sha256 = '3c8bf1f9ea66a09350a40df4f632288285ac206d99f33ab5842c408fc30b48a7'
$target = Join-Path $PSScriptRoot '..\app\windows\stockfish'
$temp = Join-Path ([IO.Path]::GetTempPath()) ("stockfish-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $temp | Out-Null
try {
  $zip = Join-Path $temp 'stockfish.zip'
  Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
  if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $sha256) { throw 'Nazorat summasi mos kelmadi' }
  Expand-Archive $zip (Join-Path $temp 'x')
  New-Item -ItemType Directory -Force -Path $target | Out-Null
  $exe = Get-ChildItem $temp -Recurse -Filter *.exe | Select-Object -First 1
  Copy-Item $exe.FullName (Join-Path $target 'stockfish.exe') -Force
  $license = Get-ChildItem $temp -Recurse -Filter 'Copying*' | Select-Object -First 1
  Copy-Item $license.FullName (Join-Path $target 'Stockfish-LICENSE.txt') -Force
} finally {
  Remove-Item $temp -Recurse -Force
}
