<#
  03 - Audio Cirrus Logic CS4206A de Apple (con sus efectos/graves) + AppleNull
       (dispositivos ACPI APP0001 SMC y APP0002 retroiluminacion, que si no quedan con error).
  Requiere ADMINISTRADOR.  Uso: 03-audio-y-applenull.ps1 -Drivers C:\imac-drivers
#>
param([Parameter(Mandatory)] [string]$Drivers)
$ErrorActionPreference = 'Stop'
Start-Transcript (Join-Path $Drivers '03-audio.log') -Force
Checkpoint-Computer -Description 'Antes de audio Cirrus y AppleNull' -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction SilentlyContinue

"== 1. Audio Cirrus Logic CS4206A (SUBSYS_106B5100)"
pnputil /add-driver (Join-Path $Drivers 'audio-cirrus\cs420x.inf') /install

"== 2. AppleNull"
pnputil /add-driver (Join-Path $Drivers 'applenull\AppleNull64.inf') /install

"== 3. Estado"
Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'HDAUDIO*' -or $_.InstanceId -like 'ACPI\APP*' } | Format-Table Status, FriendlyName, InstanceId -AutoSize -Wrap
'Prueba el sonido. En Configuracion > Sistema > Sonido > altavoces > "Mejoras de audio" estan los efectos de Apple.'
Stop-Transcript
