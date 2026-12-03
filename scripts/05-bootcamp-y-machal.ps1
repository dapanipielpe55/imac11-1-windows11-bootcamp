<#
  05 - Panel de control de Boot Camp (MSI del script 04) + MacHALDriver 6.1.7500.0.
  MacHAL se crea en arranque MANUAL y se arranca una vez: solo si sigue vivo y responde se deja
  en AUTOMATICO. Si hubiera pantalla azul, el siguiente arranque no lo carga (sin bucle).
  Requiere ADMINISTRADOR.  Uso: 05-bootcamp-y-machal.ps1 -Drivers C:\imac-drivers
#>
param([Parameter(Mandatory)] [string]$Drivers)
$ErrorActionPreference = 'Stop'
$log = Join-Path $Drivers '05-bootcamp-machal.log'
function Write-Log($m) { $l = "$(Get-Date -Format 'HH:mm:ss') $m"; Add-Content -Path $log -Value $l -Encoding utf8; Write-Host $l }
$msi = Join-Path $Drivers 'bootcamp4\BootCamp64-win11.msi'
$hal = Join-Path $Drivers 'machal-6.1.7500\MacHALDriver.sys'
if (-not (Test-Path $msi)) { throw "No encuentro $msi (ejecuta antes el script 04)." }
if ((Get-Item $hal).VersionInfo.FileVersion -ne '6.1.7500.0') { throw "$hal no es la version 6.1.7500.0" }

Write-Log '== 1. Punto de restauracion'
Checkpoint-Computer -Description 'Antes de Boot Camp y MacHAL 6.1.7500' -RestorePointType APPLICATION_INSTALL -ErrorAction SilentlyContinue

Write-Log '== 2. Instalar el Panel de control de Boot Camp (sin MacHAL viejo)'
$p = Start-Process msiexec.exe -Wait -PassThru -ArgumentList "/i `"$msi`" /qb /norestart /l*v `"$Drivers\bootcamp-msi.log`""
Write-Log "msiexec: $($p.ExitCode)  (0 o 3010 = correcto)"
if ($p.ExitCode -notin 0, 3010) { throw 'La instalacion de Boot Camp fallo; mira bootcamp-msi.log' }
powercfg /h off
$t = 'C:\Windows\System32\drivers\MacHALDriver.sys'
if ((Test-Path $t) -and (Get-Item $t).VersionInfo.FileVersion -like '6.200*') {
  sc.exe config MacHALDriver start= disabled | Out-Null; throw 'El MSI instalo el MacHAL viejo: desactivado. No reinicies sin revisar.'
}

Write-Log '== 3. Servicio de hora de Apple desactivado (cambia la hora del sistema)'
foreach ($s in 'AppleTimeSrv') { Stop-Service $s -Force -ErrorAction SilentlyContinue; Set-Service $s -StartupType Disabled -ErrorAction SilentlyContinue }

Write-Log '== 4. MacHALDriver 6.1.7500.0 en arranque MANUAL'
Copy-Item $hal $t -Force
if (Get-Service MacHALDriver -ErrorAction SilentlyContinue) { sc.exe config MacHALDriver type= kernel start= demand binPath= 'System32\drivers\MacHALDriver.sys' | ForEach-Object { Write-Log $_ } }
else { sc.exe create MacHALDriver type= kernel start= demand error= normal binPath= 'System32\drivers\MacHALDriver.sys' DisplayName= 'Mac HAL' | ForEach-Object { Write-Log $_ } }

Write-Log '== 5. PRUEBA: arrancar MacHAL (si hay pantalla azul, el siguiente arranque sale limpio)'
Start-Sleep -Seconds 2
sc.exe start MacHALDriver | ForEach-Object { Write-Log $_ }
Start-Sleep -Seconds 15
$estado = (sc.exe query MacHALDriver | Out-String)
Add-Type -Namespace W -Name K -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern IntPtr CreateFile(string n, uint a, uint s, IntPtr sa, uint c, uint f, IntPtr t);
[DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);
'@
$h = [W.K]::CreateFile('\\.\MacHALDriver', 0xC0000000, 3, [IntPtr]::Zero, 3, 0, [IntPtr]::Zero)
$abre = $h -ne [IntPtr](-1); if ($abre) { [void][W.K]::CloseHandle($h) }
Write-Log "En marcha: $($estado -match 'RUNNING')   \\.\MacHALDriver responde: $abre"

if (($estado -match 'RUNNING') -and $abre) {
  Write-Log '== 6. Funciona: MacHAL y AppleOSSMgr en AUTOMATICO'
  sc.exe config MacHALDriver start= auto | ForEach-Object { Write-Log $_ }
  Set-Service AppleOSSMgr -StartupType Automatic -ErrorAction SilentlyContinue
  Start-Service AppleOSSMgr -ErrorAction SilentlyContinue
  Write-Log 'LISTO. Abre el Panel de control de Boot Camp: pestana Brillo, y en Disco de arranque elige Windows -> Aplicar.'
  Start-Process C:\Windows\System32\AppleControlPanel.exe
} else {
  Write-Log 'MacHAL no arranco bien: queda en MANUAL (no se carga al iniciar). Revisa este registro.'
}
