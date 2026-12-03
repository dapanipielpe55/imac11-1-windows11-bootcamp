<#
  06 - Compilar e instalar BrilloiMac (teclas de brillo). Necesita el Panel de Boot Camp y
       MacHAL 6.1.7500 funcionando (script 05). Requiere ADMINISTRADOR (el Panel de Boot Camp
       corre elevado y Windows no deja que un programa normal mueva sus controles).
  Uso: 06-brillo-teclas.ps1 [-Destino "C:\Program Files\BrilloiMac"]
#>
param([string]$Destino = "$env:ProgramFiles\BrilloiMac")
$ErrorActionPreference = 'Stop'
$fuente = Join-Path $PSScriptRoot '..\brillo\BrilloiMac.cs'
$csc = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
New-Item -ItemType Directory -Force $Destino | Out-Null

"== 1. Parar la version anterior si esta en marcha"
Stop-ScheduledTask -TaskName 'BrilloiMac' -ErrorAction SilentlyContinue
Get-Process BrilloiMac -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 1

"== 2. Compilar con el compilador de C# que trae Windows (.NET Framework 4)"
& $csc /nologo /target:winexe /optimize "/out:$Destino\BrilloiMac.exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll $fuente
if ($LASTEXITCODE -ne 0) { throw 'La compilacion fallo' }

"== 3. Tarea programada: arrancar elevado al iniciar sesion"
$quien = "$env:USERDOMAIN\$env:USERNAME"
Register-ScheduledTask -TaskName 'BrilloiMac' -Force `
  -Action (New-ScheduledTaskAction -Execute "$Destino\BrilloiMac.exe") `
  -Trigger (New-ScheduledTaskTrigger -AtLogOn -User $quien) `
  -Principal (New-ScheduledTaskPrincipal -UserId $quien -LogonType Interactive -RunLevel Highest) `
  -Settings (New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero)) | Out-Null
Start-ScheduledTask -TaskName 'BrilloiMac'
Start-Sleep -Seconds 3
Get-Process BrilloiMac | Select-Object Name, Id, StartTime
'Prueba las teclas de brillo del teclado y Ctrl+F1 / Ctrl+F2. Registro: ' + "$Destino\teclas.log"
