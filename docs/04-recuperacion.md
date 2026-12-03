# 4. Recuperación si algo sale mal

## Bucle de pantallas azules `0x10D WDF_VIOLATION` (MacHAL)

Causa: un `MacHALDriver.sys` viejo (6.200.x) en arranque automático.

1. Conecta el USB de instalación de Windows y enciende con **Alt**; elige el USB.
2. En la primera pantalla del instalador pulsa **Shift+F10** (consola).
3. Busca la letra del disco de Windows (en el instalador puede no ser `C:`):

   ```
   dir C:\Windows\System32\drivers\MacHALDriver.sys
   dir D:\Windows\System32\drivers\MacHALDriver.sys
   ```

4. Renómbralo con la letra correcta:

   ```
   ren C:\Windows\System32\drivers\MacHALDriver.sys MacHALDriver.bad
   ```

5. Saca el USB y arranca con Alt → "Windows". Sin ese archivo, Windows arranca normal (solo se pierde el control de brillo).

## Pantalla interna negra

- Arranca con **Alt** y elige **"Windows"** (modo BIOS). En "EFI Boot" la pantalla queda negra con el driver de Apple: es lo esperado.
- Si también está negra en "Windows": entra por escritorio remoto o en modo seguro y quita el driver de video que no sea el 8.812:

  ```powershell
  Get-WindowsDriver -Online | Where-Object ClassName -eq 'Display' | Format-Table Driver, ProviderName, Version
  pnputil /delete-driver oemXX.inf /uninstall /force
  ```

## Deshacer el MBR híbrido

`scripts\deshacer-mbr-hibrido.ps1` escribe de vuelta el sector 0 guardado por el script 01 y borra `C:\bootmgr` y `C:\Boot`. El arranque UEFI no se toca en ningún momento, así que Alt → "EFI Boot" siempre sigue funcionando.

## El iMac ya no arranca solo en Windows

Enciende con **Alt** → "Windows" y vuelve a elegir **Windows** en *Panel de control de Boot Camp → Disco de arranque → Aplicar*.
