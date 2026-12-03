<#
  Deshacer el script 01: escribe de vuelta el sector 0 original (MBR protector GPT) y quita los
  archivos de arranque BIOS de C:. El arranque UEFI no se toca. Requiere ADMINISTRADOR.
  Uso: deshacer-mbr-hibrido.ps1 [-Respaldo C:\imac\respaldo-disco]
#>
param([string]$Respaldo = 'C:\imac\respaldo-disco')
$ErrorActionPreference = 'Stop'
$mbr = [IO.File]::ReadAllBytes("$Respaldo\mbr-sector0.bin")
if ($mbr.Length -ne 512 -or $mbr[446 + 4] -ne 0xEE -or $mbr[510] -ne 0x55 -or $mbr[511] -ne 0xAA) { throw 'mbr-sector0.bin no parece un MBR protector GPT valido.' }
$n = (Get-Partition -DriveLetter C).DiskNumber
$fs = [IO.File]::Open("\\.\PhysicalDrive$n", 'Open', 'ReadWrite', 'ReadWrite'); $fs.Position = 0; $fs.Write($mbr, 0, 512); $fs.Flush(); $fs.Close()
Remove-Item C:\bootmgr -Force -ErrorAction SilentlyContinue
Remove-Item C:\Boot -Recurse -Force -ErrorAction SilentlyContinue
"Sector 0 restaurado en el disco $n. Arranca con Alt -> 'EFI Boot'."
