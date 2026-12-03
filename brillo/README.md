# BrilloiMac

Pequeño programa (C#, .NET Framework 4, sin dependencias) para controlar el brillo del iMac11,1 en Windows 11 con el teclado.

- **Teclas de brillo del teclado** (HID *Display Brightness Increment/Decrement*, página `0x0C`, usos `0x6F`/`0x70`; en el HP TPC-P001K son **Fn+F8 / Fn+F7**): Windows mueve su indicador de brillo de 10 en 10 y guarda el valor en `VIDEONORMALLEVEL`; BrilloiMac lo lee y pone el brillo real igual, así coinciden.
- **Ctrl+F1 / Ctrl+F2**: bajar / subir en 16 pasos, como en macOS, con un indicador propio.
- Icono en la bandeja del sistema con *Bajar*, *Subir* y *Salir*.

## Cómo funciona

No toca drivers ni hardware directamente. Abre (oculto) el **Panel de control de Boot Camp** y mueve su control *Brillo* (trackbar id `1002`) con `TBM_SETPOS` + `WM_HSCROLL`, igual que si lo movieras con el ratón. El panel es quien habla con **MacHALDriver 6.1.7500**. Por eso:

- necesita el Panel de Boot Camp y MacHAL 6.1.7500 funcionando;
- tiene que correr **elevado** (el panel corre como administrador y Windows impide que un proceso normal le envíe mensajes); el script `06-brillo-teclas.ps1` lo deja en una tarea programada al iniciar sesión.

Cada tecla recibida se anota en `teclas.log`, junto al `.exe` (máximo ~300 líneas por sesión): sirve para ver qué envía un teclado distinto.

## Compilar a mano

```powershell
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /optimize /out:BrilloiMac.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll BrilloiMac.cs
```
