<#
  00 - Descargar del catalogo publico de Apple los paquetes de Boot Camp y extraer
       solo los drivers que funcionan en el iMac11,1 con Windows 11.
  No necesita administrador. Necesita 7-Zip (https://www.7-zip.org/) e internet.
  Descarga ~1,3 GB a una carpeta temporal y deja ~70 MB en -Destino.

  Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File 00-descargar-drivers-apple.ps1 -Destino D:\imac-drivers
#>
param(
  [Parameter(Mandatory)] [string]$Destino,
  [string]$SieteZip = "$env:ProgramFiles\7-Zip\7z.exe",
  [string]$Temporal = (Join-Path $env:TEMP 'imac-bootcamp-dl'),
  [switch]$ConservarDescargas
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
if (-not (Test-Path $SieteZip)) { throw "No encuentro 7-Zip en '$SieteZip'. Instalalo o indica -SieteZip." }

$paquetes = @{
  'bc4'  = 'http://swcdn.apple.com/content/downloads/57/55/041-84868-A_402D0DFI39/6uz8hhgtd4b87t00mrq0uihiop5ivumsbk/BootCampESD.pkg'  # Boot Camp 4.0.4033 (iMac11,1)
  'bc61' = 'http://swcdn.apple.com/content/downloads/48/61/061-97204/zjcotww2iqibyvy6wbx3q9d50ca4lhig85/BootCampESD.pkg'             # Boot Camp 6.1 (iMac 2017-2019): MacHAL 6.1.7500
}

function Expand-7z([string]$archivo, [string]$salida, [string[]]$filtro = @()) {
  New-Item -ItemType Directory -Force $salida | Out-Null
  & $SieteZip x -y -bso0 -bsp0 "-o$salida" $archivo @filtro
  if ($LASTEXITCODE -gt 1) { throw "7-Zip fallo ($LASTEXITCODE) con $archivo" }
}

function Get-WindowsSupport([string]$nombre) {
  $d = Join-Path $Temporal $nombre
  $pkg = Join-Path $d 'BootCampESD.pkg'
  if (-not (Test-Path $pkg)) {
    New-Item -ItemType Directory -Force $d | Out-Null
    Write-Host "Descargando $nombre ..."
    curl.exe -L --fail -s -S -o $pkg $paquetes[$nombre]
    if ($LASTEXITCODE -ne 0) { throw "Descarga fallida: $($paquetes[$nombre])" }
  }
  Expand-7z $pkg "$d\1"
  Expand-7z "$d\1\Payload~" "$d\2"
  $dmg = Get-ChildItem "$d\2" -Recurse -Filter WindowsSupport.dmg | Select-Object -First 1
  if (-not $dmg) { throw "No encuentro WindowsSupport.dmg en $nombre" }
  Expand-7z $dmg.FullName "$d\3"
  return "$d\3"
}

New-Item -ItemType Directory -Force $Destino | Out-Null

# --- Boot Camp 4.0.4033: video ATI 8.812, audio Cirrus, AppleNull, BootCamp64.msi
$ws4 = Get-WindowsSupport 'bc4'
$drv4 = Get-ChildItem $ws4 -Recurse -Directory -Filter Drivers | Select-Object -First 1
Write-Host 'Extrayendo video ATI 8.812 ...'
Expand-7z (Join-Path $drv4.FullName 'ATI\ATIGraphicsSetup.exe') "$Temporal\ati"
$inf = Get-ChildItem "$Temporal\ati" -Recurse -Filter C7116524.inf | Select-Object -First 1
if (-not $inf) { throw 'No encuentro C7116524.inf en ATIGraphicsSetup.exe' }
Copy-Item "$($inf.DirectoryName)\*" (New-Item -ItemType Directory -Force "$Destino\video-ati-8.812").FullName -Recurse -Force

Write-Host 'Extrayendo audio Cirrus ...'
Expand-7z (Join-Path $drv4.FullName 'Cirrus\CirrusAudio64.exe') "$Destino\audio-cirrus"
Write-Host 'Extrayendo AppleNull ...'
Expand-7z (Join-Path $drv4.FullName 'Apple\x64\AppleNullDriver64.exe') "$Destino\applenull"
New-Item -ItemType Directory -Force "$Destino\bootcamp4" | Out-Null
Copy-Item (Join-Path $drv4.FullName 'Apple\BootCamp64.msi') "$Destino\bootcamp4\BootCamp64.msi" -Force

# --- Boot Camp 6.1 (061-97204): solo MacHALDriver 6.1.7500.0
$ws61 = Get-WindowsSupport 'bc61'
$hal = Get-ChildItem $ws61 -Recurse -Filter MacHALDriver.sys | Select-Object -First 1
New-Item -ItemType Directory -Force "$Destino\machal-6.1.7500" | Out-Null
Copy-Item "$($hal.DirectoryName)\*" "$Destino\machal-6.1.7500" -Force

# --- Comprobaciones
$ver = (Get-Item "$Destino\machal-6.1.7500\MacHALDriver.sys").VersionInfo.FileVersion
$firma = (Get-AuthenticodeSignature "$Destino\machal-6.1.7500\MacHALDriver.sys").Status
$ok944a = Select-String -Path "$Destino\video-ati-8.812\C7116524.inf" -Pattern 'DEV_944A&SUBSYS_00B5106B' -Quiet
Write-Host ''
Write-Host "MacHALDriver: $ver (firma: $firma)  -> se espera 6.1.7500.0, Valid"
Write-Host "C7116524.inf incluye DEV_944A&SUBSYS_00B5106B: $ok944a"
Write-Host "cs420x.inf: $(Test-Path "$Destino\audio-cirrus\cs420x.inf")   AppleNull64.inf: $(Test-Path "$Destino\applenull\AppleNull64.inf")"
if (-not $ConservarDescargas) { Remove-Item $Temporal -Recurse -Force }
Write-Host "Listo: $Destino"
