<#
  04 - Crear BootCamp64-win11.msi a partir del BootCamp64.msi ORIGINAL de Boot Camp 4.0.4033
       (paquete 041-84868). La copia instala solo los servicios y el Panel de control de Boot Camp
       en Windows 11, y NO instala ni arranca el MacHALDriver 6.200.1.5 (pantalla azul 0x10D).
  No necesita administrador. El MSI original no se modifica.
  Uso: 04-crear-msi-bootcamp-win11.ps1 -Drivers C:\imac-drivers
#>
param([Parameter(Mandatory)] [string]$Drivers)
$ErrorActionPreference = 'Stop'
$src = [string](Join-Path $Drivers 'bootcamp4\BootCamp64.msi')
$dst = [string](Join-Path $Drivers 'bootcamp4\BootCamp64-win11.msi')
if (-not (Test-Path $src)) { throw "No encuentro $src (ejecuta antes el script 00)." }
Copy-Item $src $dst -Force
(Get-Item $dst).IsReadOnly = $false

$wi = New-Object -ComObject WindowsInstaller.Installer
function Invoke-M($o, $m, $a) { $o.GetType().InvokeMember($m, 'InvokeMethod', $null, $o, $a) }
function Get-S($r, $i) { $r.GetType().InvokeMember('StringData', 'GetProperty', $null, $r, $i) }
$db = Invoke-M $wi 'OpenDatabase' @($dst, 1)
function Invoke-Sql([string]$q) { $v = Invoke-M $db 'OpenView' @($q); Invoke-M $v 'Execute' $null | Out-Null; Invoke-M $v 'Close' $null | Out-Null; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($v) }
function Disable-Action([string]$a) { foreach ($t in 'InstallExecuteSequence', 'InstallUISequence') { Invoke-Sql "UPDATE ``$t`` SET ``Condition``='0' WHERE ``Action``='$a'" } }

"1. Quitar las condiciones de modelo/sistema (solo queda 'Windows Vista o posterior y elevado')"
Invoke-Sql "DELETE FROM ``LaunchCondition`` WHERE ``Condition`` <> '(VersionNT>=600) Imp (MsiRunningElevated)'"

"2. Desactivar los instaladores de drivers viejos y acciones que fallan en Windows 11"
$v = Invoke-M $db 'OpenView' @('SELECT `Action`, `Source` FROM `CustomAction`'); Invoke-M $v 'Execute' $null | Out-Null
$off = @()
while ($r = Invoke-M $v 'Fetch' $null) {
  $a = Get-S $r 1; $s = Get-S $r 2
  if ($s -eq 'TARGETDIR' -or $a -in 'AppleSoftwareUpdate', 'NVidia_Chipset_Install', 'remove_ar5416sys', 'CA_SetBTKey', 'CA_SetAppleBTBKey', 'CA_SetAtherosRegKey', 'CA_SetVolumeName', 'GetIntelGRXID', 'CA_EnumATIGfxCards') { $off += $a }
}
Invoke-M $v 'Close' $null | Out-Null; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($v)
$off | ForEach-Object { Disable-Action $_ }
"   desactivadas: $($off -join ', ')"

"3. NO instalar ni arrancar MacHALDriver 6.200.1.5 (se instala la 6.1.7500 con el script 05)"
Invoke-Sql "UPDATE ``Component`` SET ``Condition``='0' WHERE ``Component``='MacHALDriver.sys'"
Invoke-Sql "DELETE FROM ``ServiceControl`` WHERE ``Name``='MacHALDriver'"
Disable-Action 'CreateMacHALService'

"4. No tocar la configuracion de hibernacion"
Invoke-Sql "DELETE FROM ``Registry`` WHERE ``Name``='Set_Hibernation'"

"5. Plantilla x64;1033 (evita el conflicto del transform de idioma embebido)"
$si = $db.GetType().InvokeMember('SummaryInformation', 'GetProperty', $null, $db, @(20))
$si.GetType().InvokeMember('Property', 'SetProperty', $null, $si, @(7, 'x64;1033'))
Invoke-M $si 'Persist' $null | Out-Null
Invoke-M $db 'Commit' $null | Out-Null
[void][Runtime.InteropServices.Marshal]::ReleaseComObject($si); [void][Runtime.InteropServices.Marshal]::ReleaseComObject($db); [GC]::Collect()

"Comprobacion:"
$db = Invoke-M $wi 'OpenDatabase' @($dst, 0)
$v = Invoke-M $db 'OpenView' @("SELECT ``Condition`` FROM ``Component`` WHERE ``Component``='MacHALDriver.sys'"); Invoke-M $v 'Execute' $null | Out-Null
"   condicion del componente MacHALDriver.sys: '$(Get-S (Invoke-M $v 'Fetch' $null) 1)'  (debe ser 0)"
$v = Invoke-M $db 'OpenView' @("SELECT ``Name`` FROM ``ServiceControl`` WHERE ``Name``='MacHALDriver'"); Invoke-M $v 'Execute' $null | Out-Null
"   control de servicio MacHALDriver presente: $([bool](Invoke-M $v 'Fetch' $null))  (debe ser False)"
"Creado: $dst"

