<#
  01 - Anadir arranque BIOS/Legacy (como Boot Camp 2009) a un Windows instalado en UEFI,
       SIN tocar el arranque UEFI. Solo hace falta si Windows quedo instalado en UEFI (disco GPT).

  Hace: MBR hibrido (0xEE + particion de Windows como NTFS activa), codigo MBR de Windows,
        bcdboot /f BIOS en la particion de Windows y BCD con device=boot. Desactiva la hibernacion.
  Requisitos: ADMINISTRADOR, sgdisk64.exe (gdisk para Windows), el USB de instalacion de Windows
        conectado (se usa su boot\bootsect.exe), BitLocker desactivado en C:.
  Respaldos: sector 0 y GPT en -Respaldo. Deshacer: deshacer-mbr-hibrido.ps1, o arrancar con Alt -> "EFI Boot".

  Uso: 01-arranque-bios-mbr-hibrido.ps1 -Sgdisk C:\imac\gdisk\sgdisk64.exe [-Respaldo C:\imac\respaldo-disco] [-Bootsect E:\boot\bootsect.exe]
#>
param(
  [Parameter(Mandatory)] [string]$Sgdisk,
  [string]$Respaldo = 'C:\imac\respaldo-disco',
  [string]$Bootsect
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Respaldo | Out-Null
Start-Transcript "$Respaldo\01-arranque-bios.log" -Force

try {
  "== 0. Comprobaciones"
  $part = Get-Partition -DriveLetter C
  $disk = Get-Disk -Number $part.DiskNumber
  if ($disk.PartitionStyle -ne 'GPT') { throw "El disco $($disk.Number) es $($disk.PartitionStyle), no GPT: Windows ya esta en MBR y no hace falta este script." }
  $sector = $disk.LogicalSectorSize
  if ($sector -ne 512) { throw "Sector logico de $sector bytes: el script solo contempla 512." }
  $total = [long]($disk.Size / 512)
  $inicioC = [long]($part.Offset / 512)
  $numC = $part.PartitionNumber
  $dev = "\\.\PhysicalDrive$($disk.Number)"
  "Disco $($disk.Number): $total sectores. C: = particion $numC, empieza en el sector $inicioC"
  if ($numC -gt 3) { throw "C: es la particion GPT numero $numC; un MBR hibrido sencillo solo cubre las 3 primeras." }
  if ((manage-bde -status C: | Out-String) -match 'Protecci.n activada|Protection On') { throw 'BitLocker esta activo en C:. Desactivalo primero.' }
  if (-not (Test-Path $Sgdisk)) { throw "No encuentro sgdisk en $Sgdisk" }
  if (-not $Bootsect) {
    $Bootsect = (Get-PSDrive -PSProvider FileSystem | ForEach-Object { Join-Path $_.Root 'boot\bootsect.exe' } | Where-Object { Test-Path $_ } | Select-Object -First 1)
  }
  if (-not $Bootsect -or -not (Test-Path $Bootsect)) { throw 'No encuentro boot\bootsect.exe: conecta el USB de instalacion de Windows o indica -Bootsect.' }
  "bootsect: $Bootsect"

  function Read-Sectors([long]$lba, [int]$count) {
    $fs = [IO.File]::Open($dev, 'Open', 'Read', 'ReadWrite'); $fs.Position = $lba * 512
    $b = New-Object byte[] ($count * 512); [void]$fs.Read($b, 0, $b.Length); $fs.Close(); return ,$b
  }
  function Write-Sector0([byte[]]$b) {
    $fs = [IO.File]::Open($dev, 'Open', 'ReadWrite', 'ReadWrite'); $fs.Position = 0; $fs.Write($b, 0, 512); $fs.Flush(); $fs.Close()
  }
  function Show-Mbr([byte[]]$m) {
    for ($i = 0; $i -lt 4; $i++) { $o = 446 + 16 * $i; "  entrada {0}: estado=0x{1:X2} tipo=0x{2:X2} inicio={3} sectores={4}" -f $i, $m[$o], $m[$o + 4], [BitConverter]::ToUInt32($m, $o + 8), [BitConverter]::ToUInt32($m, $o + 12) }
  }

  "== 1. Respaldos (sector 0, GPT inicial y final)"
  [IO.File]::WriteAllBytes("$Respaldo\mbr-sector0.bin", (Read-Sectors 0 1))
  [IO.File]::WriteAllBytes("$Respaldo\gpt-inicio-0-33.bin", (Read-Sectors 0 34))
  [IO.File]::WriteAllBytes("$Respaldo\gpt-final.bin", (Read-Sectors ($total - 33) 33))
  $m = Read-Sectors 0 1
  if ($m[446 + 4] -ne 0xEE) { throw 'El sector 0 no es un MBR protector GPT normal (0xEE); no sigo.' }
  Show-Mbr $m

  "== 2. Desactivar hibernacion / inicio rapido"
  powercfg /h off

  "== 3. Obtener el codigo MBR de Windows (disco virtual MBR temporal + bootsect)"
  $vhd = "$Respaldo\mbr-temp.vhd"
  $used = (Get-PSDrive -PSProvider FileSystem).Name
  $letra = ('V', 'W', 'X', 'Y', 'Q', 'R' | Where-Object { $used -notcontains $_ } | Select-Object -First 1)
  "create vdisk file=`"$vhd`" maximum=16 type=fixed`nselect vdisk file=`"$vhd`"`nattach vdisk`nconvert mbr`ncreate partition primary`nformat fs=fat quick`nassign letter=$letra" | Set-Content "$Respaldo\dp-create.txt" -Encoding ascii
  diskpart /s "$Respaldo\dp-create.txt"
  & $Bootsect /nt60 "$($letra):" /mbr
  "select vdisk file=`"$vhd`"`ndetach vdisk" | Set-Content "$Respaldo\dp-detach.txt" -Encoding ascii
  diskpart /s "$Respaldo\dp-detach.txt"
  $vb = New-Object byte[] 512; $f = [IO.File]::OpenRead($vhd); [void]$f.Read($vb, 0, 512); $f.Close()
  Remove-Item $vhd -Force
  $code = [byte[]]$vb[0..439]
  if (-not [Text.Encoding]::ASCII.GetString($code).Contains('Invalid partition table')) { throw 'El codigo MBR obtenido no parece el de Windows.' }
  [IO.File]::WriteAllBytes("$Respaldo\codigo-mbr-windows.bin", $code)

  "== 4. MBR hibrido: 0xEE + particion $numC (C:) como NTFS"
  & $Sgdisk -h $numC $dev
  if ($LASTEXITCODE -ne 0) { throw "sgdisk -h fallo ($LASTEXITCODE)" }
  $m = Read-Sectors 0 1; Show-Mbr $m

  "== 5. C: activa + codigo de arranque de Windows"
  $idx = -1
  for ($i = 0; $i -lt 4; $i++) { $o = 446 + 16 * $i; if ([BitConverter]::ToUInt32($m, $o + 8) -eq $inicioC -and $m[$o + 4] -eq 0x07) { $idx = $i } }
  if ($idx -lt 0) { throw "No encuentro la entrada de C: (inicio $inicioC, tipo 07) en el MBR hibrido." }
  for ($i = 0; $i -lt 4; $i++) { $m[446 + 16 * $i] = 0 }
  $m[446 + 16 * $idx] = 0x80
  [Array]::Copy($code, 0, $m, 0, 440)
  if (($m[440] + $m[441] + $m[442] + $m[443]) -eq 0) { $sig = New-Object byte[] 4; (New-Object Random).NextBytes($sig); $sig[3] = $sig[3] -bor 1; [Array]::Copy($sig, 0, $m, 440, 4) }
  Write-Sector0 $m
  $m = Read-Sectors 0 1; Show-Mbr $m

  "== 6. Archivos de arranque BIOS en C:"
  bcdboot C:\Windows /s C: /f BIOS
  if ($LASTEXITCODE -ne 0) { throw "bcdboot fallo ($LASTEXITCODE)" }
  "== 7. BCD de BIOS con dispositivos relativos"
  $s = 'C:\Boot\BCD'
  bcdedit /store $s /set '{bootmgr}' device boot
  bcdedit /store $s /set '{default}' device boot
  bcdedit /store $s /set '{default}' osdevice boot
  bcdedit /store $s /set '{bootmgr}' timeout 5
  & $Sgdisk -v $dev
  ''
  "LISTO. Copia la carpeta $Respaldo a un USB. Luego Reiniciar (no Apagar) manteniendo Alt y elige 'Windows'."
} catch {
  "ERROR: $_"
  'Se detuvo. El arranque UEFI no se ha tocado. Si ya se escribio el sector 0, deshacer-mbr-hibrido.ps1 lo restaura.'
}
Stop-Transcript
