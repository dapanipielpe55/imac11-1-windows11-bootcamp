# Windows 11 en iMac11,1 (iMac 27" finales de 2009) — video, audio, brillo y arranque

Guía y scripts para dejar **Windows 11 funcionando por completo** en un **iMac11,1** (27", finales de 2009, ATI Mobility Radeon HD 4850):

| Qué | Resultado |
|---|---|
| Pantalla interna 2560×1440 | ✅ con el driver ATI **8.812** de Apple, arrancando en modo **BIOS/Legacy** |
| Arranque directo a Windows (sin pulsar Alt) | ✅ desde el Panel de control de Boot Camp |
| Audio con los efectos/graves de Apple | ✅ driver Cirrus Logic CS4206A de Boot Camp 4 |
| Brillo desde el Panel de Boot Camp | ✅ con **MacHALDriver 6.1.7500.0** (Boot Camp 6.1) |
| Brillo con las teclas del teclado (Fn+F7/F8 de un teclado HP, o Ctrl+F1/F2) | ✅ con el programa incluido [`BrilloiMac`](brillo/) |

> **English summary:** On an iMac11,1 (late 2009, Radeon HD 4850) the internal 2560×1440 panel stays black on Windows 11 when Windows boots in UEFI mode, with any driver. It lights up when Windows boots in **legacy BIOS (CSM)** mode — like Boot Camp did in 2009 — with Apple's ATI driver **8.812** from Boot Camp 4. The old MacHALDriver (6.200.1.5 / 6.200.1.7) bluescreens Windows 11 with `0x10D WDF_VIOLATION`; **MacHALDriver 6.1.7500.0** from a 2019+ Boot Camp 6.1 package works and brings back brightness control and the Startup Disk setting. Scripts and docs are in Spanish.

## Por qué la pantalla interna queda negra

El panel interno de este iMac está conectado por DisplayPort interno al **"Link B"** de la GPU, un cableado propio de Apple. Con Windows arrancado en **UEFI**, ni el driver de Windows Update (8.970.100.9001) ni el de Apple (8.812) consiguen encender el panel (`SetDisplayConfig` devuelve 1610). Arrancando en **modo BIOS/CSM**, como instalaba Boot Camp en 2009, el driver de Apple 8.812 lo enciende a 2560×1440. Detalles en [docs/01-diagnostico.md](docs/01-diagnostico.md).

## Documentos

1. [Diagnóstico: qué se probó y qué falló](docs/01-diagnostico.md)
2. [Reinstalación paso a paso](docs/02-reinstalacion.md)
3. [De dónde sale cada driver](docs/03-drivers.md)
4. [Recuperación si algo sale mal](docs/04-recuperacion.md)

## Scripts

| Script | Qué hace | Admin |
|---|---|---|
| [`scripts/00-descargar-drivers-apple.ps1`](scripts/00-descargar-drivers-apple.ps1) | Descarga los paquetes de Boot Camp del catálogo público de Apple y extrae solo los drivers necesarios | No |
| [`scripts/01-arranque-bios-mbr-hibrido.ps1`](scripts/01-arranque-bios-mbr-hibrido.ps1) | Añade arranque BIOS a un Windows instalado en UEFI (MBR híbrido, como Boot Camp) | Sí |
| [`scripts/02-video-ati-8812.ps1`](scripts/02-video-ati-8812.ps1) | Bloquea los drivers de Windows Update e instala el driver ATI 8.812 de Apple | Sí |
| [`scripts/03-audio-y-applenull.ps1`](scripts/03-audio-y-applenull.ps1) | Audio Cirrus de Apple + AppleNull (quita dispositivos con error) | Sí |
| [`scripts/04-crear-msi-bootcamp-win11.ps1`](scripts/04-crear-msi-bootcamp-win11.ps1) | Crea una copia del instalador de Boot Camp 4 que funciona en Windows 11 y **no** instala el MacHAL viejo | No |
| [`scripts/05-bootcamp-y-machal.ps1`](scripts/05-bootcamp-y-machal.ps1) | Instala el Panel de Boot Camp + MacHALDriver 6.1.7500 (prueba controlada antes de dejarlo fijo) | Sí |
| [`scripts/06-brillo-teclas.ps1`](scripts/06-brillo-teclas.ps1) | Compila e instala `BrilloiMac` (teclas de brillo) | Sí |
| [`scripts/deshacer-mbr-hibrido.ps1`](scripts/deshacer-mbr-hibrido.ps1) | Devuelve el sector 0 del disco a como estaba antes del script 01 | Sí |

Los scripts que necesitan administrador se lanzan así (cambia la ruta):

```powershell
Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-NoExit','-File','C:\ruta\al\script.ps1'
```

## Qué NO hacer

- **No instales el `MacHALDriver.sys` de Boot Camp 4 (6.200.1.5) ni de Boot Camp 5.1 (6.200.1.7)** en Windows 11: pantalla azul `0x10D WDF_VIOLATION` en segundos y, si queda en arranque automático, bucle de pantallas azules.
- **No instales el `BootCamp64.msi` original** sin el script 04: arranca el MacHAL viejo nada más instalarse.
- No dejes que Windows Update cambie el driver de video (el script 02 lo bloquea).

## Estado

Probado el 3 de diciembre de 2026 en un iMac11,1 con Windows 11 IoT Enterprise LTSC 2024 (24H2), disco interno de 250 GB. El procedimiento se hizo a mano sobre una instalación existente; los scripts de este repositorio son la versión ordenada y generalizada de esos pasos y **no se han probado todavía en una reinstalación desde cero**. Si los usas, lee cada script antes de ejecutarlo.

## Licencia

El código de este repositorio (scripts y `BrilloiMac`) está bajo licencia MIT. Los drivers y programas de Apple, AMD/ATI y Cirrus Logic **no se incluyen**: son de sus respectivos dueños y se descargan de los servidores públicos de Apple con el script 00.
