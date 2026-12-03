<#
  02 - Video: driver ATI 8.812 de Apple (Boot Camp 4) para la Radeon HD 4850 del iMac11,1.
  Ejecutar YA ARRANCADO EN MODO BIOS ("Windows" en el menu de Alt). Requiere ADMINISTRADOR.
  Uso: 02-video-ati-8812.ps1 -Drivers C:\imac-drivers
#>
param([Parameter(Mandatory)] [string]$Drivers)
$ErrorActionPreference = 'Stop'
Start-Transcript (Join-Path $Drivers '02-video.log') -Force
$inf = Join-Path $Drivers 'video-ati-8.812\C7116524.inf'
if (-not (Test-Path $inf)) { throw "No encuentro $inf (ejecuta antes el script 00)." }

"== 1. Que Windows Update no instale drivers (si no, vuelve a poner el 8.970)"
New-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Force | Out-Null
Set-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name ExcludeWUDriversInQualityUpdate -Value 1 -Type DWord

"== 2. Quitar drivers de video AMD/ATI que no sean el 8.812"
Get-WindowsDriver -Online | Where-Object { $_.ClassName -eq 'Display' -and $_.ProviderName -match 'AMD|ATI|Advanced Micro' -and $_.Version -notlike '8.812*' } |
  ForEach-Object { "Quitando $($_.Driver) $($_.ProviderName) $($_.Version)"; pnputil /delete-driver $_.Driver /uninstall /force }

"== 3. Punto de restauracion e instalacion del 8.812"
Checkpoint-Computer -Description 'Antes de driver ATI 8.812' -RestorePointType DEVICE_DRIVER_INSTALL -ErrorAction SilentlyContinue
pnputil /add-driver $inf /install
Start-Sleep -Seconds 10

"== 4. Estado"
Get-CimInstance Win32_VideoController | Format-List Name, DriverVersion, Status, CurrentHorizontalResolution, CurrentVerticalResolution
'Reinicia (Alt -> "Windows" si aun no es el arranque por defecto).'
Stop-Transcript
