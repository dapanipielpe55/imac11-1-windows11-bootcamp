# 1. Diagnóstico: qué se probó y qué falló

## El equipo

- **iMac11,1** (27", finales de 2009)
- GPU **ATI Mobility Radeon HD 4850** (RV770): `PCI\VEN_1002&DEV_944A&SUBSYS_00B5106B`, VBIOS 113-B91101-009
- Panel interno 2560×1440 por **DisplayPort interno, Link B**
- Audio **Cirrus Logic CS4206A**: `HDAUDIO\FUNC_01&VEN_1013&DEV_4206&SUBSYS_106B5100`
- Windows 11 24H2 instalado desde un USB hecho con Rufus, **en modo UEFI**

## Video

| Intento | Arranque | Resultado |
|---|---|---|
| Driver de Windows Update **8.970.100.9001** | UEFI | Se instala, el panel interno queda **negro** |
| Driver de Apple **8.812.0.0000** (Boot Camp 4, `C7116524.inf`) | UEFI | Panel **negro**; `SetDisplayConfig` → error 1610 |
| AMD Catalyst / "ATIGraphicsLegacy" de Boot Camp 5.1 | — | No incluyen `DEV_944A` (son para HD 5000 en adelante) |
| Driver de Apple **8.812** | **BIOS/CSM** | ✅ **"ATI Radeon HD 4850" a 2560×1440 en la pantalla interna** |

**Causa:** el panel interno cuelga del *Link B* de la salida DisplayPort, un cableado propio de Apple. Con el firmware en modo UEFI (GOP) el driver no consigue entrenar ese enlace; arrancando por el CSM (BIOS heredado), que es como Boot Camp instalaba Windows en estos iMac, el VBIOS deja la GPU en el estado que el driver de Apple espera. Un parche de 2026 para el driver `amdgpu`/`radeon` de Linux (lista amd-gfx) trata el mismo problema del Link B en este iMac.

Mientras la pantalla interna estaba negra, el equipo se manejaba por escritorio remoto (RustDesk crea una pantalla virtual).

### Cómo se consiguió arrancar en BIOS sin reinstalar

Windows estaba instalado en un disco GPT con arranque UEFI. Se hizo lo mismo que hacía el Asistente Boot Camp de Apple:

1. **MBR híbrido** con `sgdisk -h 3`: la primera entrada `0xEE` protege el GPT y la partición de Windows aparece además como partición MBR tipo `07` (NTFS), marcada **activa**.
2. Código de arranque MBR de Windows en el sector 0 (obtenido de un disco virtual MBR temporal con `bootsect /nt60 /mbr`, porque `bootsect` se niega a escribir en un disco GPT).
3. `bcdboot C:\Windows /s C: /f BIOS` y BCD con `device=boot` / `osdevice=boot`.
4. Hibernación e inicio rápido desactivados (`powercfg /h off`), para no mezclar los dos modos de arranque.

El arranque UEFI no se tocó: al encender con **Alt** aparecen **"Windows"** (BIOS, funciona) y **"EFI Boot"** (UEFI, pantalla negra).

## Audio

El driver **Cirrus Logic CS4206A 6.6001.1.30** de Boot Camp 4 (`cs420x.inf`) funciona en Windows 11, incluido su efecto de audio (APO "Cirrus Audio Effects", `CirrusAPO_x64.dll`), que da los graves característicos del iMac. Se nota al activar/desactivar *Mejoras de audio*.

## Brillo y "Disco de arranque": MacHALDriver

El Panel de control de Boot Camp (pestañas *Disco de arranque*, *Brillo*, *Alimentación*) necesita el driver **MacHALDriver** (acceso al SMC/NVRAM). Sin él, el panel abre pero no hace nada. El brillo no se puede controlar por los caminos de Windows: `WmiMonitorBrightness` → incompatible, sin DDC/CI, sin `\\.\LCD`.

| Versión | Origen | Resultado en Windows 11 |
|---|---|---|
| **6.200.1.5** (junio 2011) | Boot Camp 4.0.4033 | ❌ Pantalla azul **`0x10D WDF_VIOLATION`** (parámetros 5, 0, 0x1023) en segundos. Instalado por el MSI de Boot Camp → **bucle de pantallas azules** |
| **6.200.1.7** (enero 2014) | Boot Camp 5.1.5621 | ❌ La misma pantalla azul, arrancado a mano en modo manual |
| **6.1.7500.0** (febrero 2019) | Boot Camp 6.1, paquete de Apple `061-97204` (iMac 2017–2019) | ✅ **Funciona**: el brillo cambia desde el panel y la pestaña *Disco de arranque* deja "Windows" (BIOS) como arranque por defecto |

Microsoft documentó el problema de los MacHAL antiguos en la [KB4510977](https://support.microsoft.com/en-au/help/4510977/updating-to-windows-10-version-1903-on-apple-mac-devices-introduced-be): desde Windows 10 1903 bloquea la actualización en Mac con un `MacHALDriver.sys` de septiembre de 2011 o anterior. La versión 6.1.7500 es posterior a ese bloqueo y, aunque viene en un paquete para iMac más nuevos, funciona en el iMac11,1.

## Teclas de brillo

El programa de la bandeja de Boot Camp solo atiende las teclas de brillo de **teclados Apple** (driver KeyMagic). Con un teclado normal no hacen nada. El teclado usado aquí (HP TPC-P001K, USB `VID_0461&PID_4E8E`) envía en **Fn+F7 / Fn+F8** los códigos HID estándar *Display Brightness Decrement/Increment* (página de consumidor `0x0C`, usos `0x70` / `0x6F`). Windows los recibe, muestra su indicador de brillo (de 10 en 10) y guarda el valor en la configuración de energía `VIDEONORMALLEVEL`, pero no puede aplicarlo a este panel.

[`BrilloiMac`](../brillo/) cierra ese hueco: escucha esas teclas (Raw Input), lee el valor que marca Windows y mueve el control *Brillo* del Panel de Boot Camp (que es quien habla con MacHAL), así el brillo real y el indicador de Windows coinciden. **Ctrl+F1 / Ctrl+F2** cambian el brillo en 16 pasos, como en macOS.

## Otros ajustes

- `ExcludeWUDriversInQualityUpdate = 1`: Windows Update no reemplaza el driver de video.
- Servicio **AppleTimeSrv** desactivado: cambiaba la hora del sistema.
- Driver **AppleNull** de Boot Camp para los dispositivos ACPI `APP0001` (SMC) y `APP0002` (retroiluminación), que si no quedan con error.
