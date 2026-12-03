# 2. Reinstalación paso a paso

> Esta es la versión ordenada de lo que funcionó. Los scripts generalizan los pasos manuales originales y **no se han probado todavía en una reinstalación desde cero**: lee cada uno antes de ejecutarlo y guarda los registros (`.log`) que dejan.

## 0. Antes de borrar nada

1. Descarga y extrae los drivers **antes** de reinstalar, desde cualquier PC con Windows e internet:
   - instala [7-Zip](https://www.7-zip.org/) (necesario para abrir los paquetes de Apple);
   - ejecuta `scripts\00-descargar-drivers-apple.ps1 -Destino E:\imac-drivers` (sin administrador). Descarga unos 1,3 GB y deja unos 70 MB de drivers.
2. Copia a un USB: la carpeta de drivers, este repositorio y [gdisk/sgdisk](https://sourceforge.net/projects/gptfdisk/files/gptfdisk/) para Windows (`sgdisk64.exe`, solo hace falta si acabas en el paso 3).
3. Usa una edición de Windows 11 con licencia válida (Home/Pro con su clave o licencia digital). Las ediciones *Evaluation* caducan y no se pueden activar.

## 1. USB de instalación con Rufus

Intenta primero que Windows se instale **directamente en modo BIOS**; así no hace falta el MBR híbrido:

- **Esquema de partición: MBR**
- **Sistema de destino: BIOS (o UEFI-CSM)**
- En el diálogo de opciones de Rufus, marca quitar los requisitos de **TPM 2.0 / Secure Boot / 4 GB de RAM** y, si quieres, crear una cuenta local.

Enciende el iMac con **Alt** pulsado:

- Si el USB aparece como **"Windows"** → arráncalo ahí, borra todas las particiones del disco interno e instala. Windows quedará en **MBR puro con arranque BIOS**. **Sáltate el paso 3.**
- Si el USB solo aparece como **"EFI Boot"** → este iMac no arranca ese USB en modo BIOS (les pasa a muchos Mac anteriores a 2012; por eso el Asistente Boot Camp de 2009 pedía el DVD). Tienes dos caminos:
  - instalar desde un **DVD** de Windows (sí arranca en modo BIOS), o
  - instalar en UEFI (USB hecho con Rufus en *GPT / UEFI*) y hacer el **paso 3**.

> Consejo: instala **sin cable de red** hasta terminar el paso 4, para que Windows Update no meta su driver de video 8.970 antes de tiempo.

## 2. Instalar Windows

Instalación normal. Mientras Windows arranque en UEFI, la pantalla interna funciona con el adaptador básico de Microsoft (sin el driver de AMD).

## 3. Solo si Windows quedó instalado en UEFI: añadir arranque BIOS

Con el USB de instalación de Windows **conectado** (el script usa su `boot\bootsect.exe`) y `sgdisk64.exe` a mano:

```powershell
Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-NoExit','-File','C:\imac\scripts\01-arranque-bios-mbr-hibrido.ps1','-Sgdisk','C:\imac\gdisk\sgdisk64.exe'
```

El script guarda copias del sector 0 y de la tabla GPT en `C:\imac\respaldo-disco` (cópialas al USB). Después: **Reiniciar** (no Apagar) manteniendo **Alt** y elige **"Windows"**.

Para deshacerlo: `scripts\deshacer-mbr-hibrido.ps1`, o simplemente arranca con Alt → "EFI Boot".

## 4. Video: driver ATI 8.812 de Apple

Ya arrancado en modo BIOS ("Windows"):

```powershell
Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-NoExit','-File','C:\imac\scripts\02-video-ati-8812.ps1','-Drivers','C:\imac-drivers'
```

Bloquea los drivers de Windows Update, quita el 8.970 si ya estaba e instala el 8.812. Reinicia (Alt → "Windows"). Deberías ver **ATI Radeon HD 4850** a **2560×1440**. Ya puedes conectar la red.

> Si la pantalla queda negra: arranca con Alt → "EFI Boot" o en modo seguro y mira [04-recuperacion.md](04-recuperacion.md).

## 5. Audio y dispositivos de Apple

```powershell
Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-NoExit','-File','C:\imac\scripts\03-audio-y-applenull.ps1','-Drivers','C:\imac-drivers'
```

## 6. Panel de Boot Camp + MacHAL 6.1.7500 (brillo y disco de arranque)

1. Crea el instalador modificado (sin administrador):

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File C:\imac\scripts\04-crear-msi-bootcamp-win11.ps1 -Drivers C:\imac-drivers
   ```

2. Instálalo junto con MacHAL 6.1.7500:

   ```powershell
   Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-NoExit','-File','C:\imac\scripts\05-bootcamp-y-machal.ps1','-Drivers','C:\imac-drivers'
   ```

   El script arranca MacHAL primero en **modo manual**; solo si sigue vivo y responde lo deja en automático. Si hubiera pantalla azul, el siguiente arranque sale limpio.

3. Abre el **Panel de control de Boot Camp**:
   - pestaña **Brillo**: mueve el control y comprueba que cambia;
   - pestaña **Disco de arranque**: elige **Windows** → **Aplicar** → **Aceptar** (no pulses "Reiniciar…").

4. Reinicia **sin pulsar Alt**: debería entrar solo en Windows.

## 7. Teclas de brillo

```powershell
Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-NoExit','-File','C:\imac\scripts\06-brillo-teclas.ps1'
```

Compila [`BrilloiMac`](../brillo/) con el compilador de C# que trae Windows y lo deja arrancando al iniciar sesión. Teclas: las de brillo del teclado (Fn+F7/F8 en el HP TPC-P001K) y **Ctrl+F1 / Ctrl+F2**. Si tu teclado envía otra cosa, mira `teclas.log` junto al programa.

## Resultado esperado

- Arranca directamente en Windows, pantalla interna a 2560×1440.
- Audio con los efectos de Apple.
- Brillo desde el Panel de Boot Camp y desde el teclado, sincronizado con el indicador de Windows.
