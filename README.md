# Windows 11 en iMac11,1 (iMac 27" finales de 2009) — video, audio, brillo y arranque

Guía y scripts para dejar **Windows 11 funcionando por completo** en un **iMac11,1** (27", finales de 2009, ATI Mobility Radeon HD 4850):

| Qué | Resultado |
|---|---|
| Pantalla interna 2560×1440 | ✅ con el driver ATI **8.812** de Apple, arrancando en modo **BIOS/Legacy** |
| Arranque directo a Windows (sin pulsar Alt) | ✅ desde el Panel de control de Boot Camp |
| Audio con los efectos/graves de Apple | ✅ driver Cirrus Logic CS4206A de Boot Camp 4 |
| Brillo desde el Panel de Boot Camp | ✅ con **MacHALDriver 6.1.7500.0** (Boot Camp 6.1) |
| Brillo con las teclas del teclado (Fn+F7/F8 de un teclado HP, o Ctrl+F1/F2) | ✅ con el programa incluido [`BrilloiMac`](brillo/) |

> **English summary:** On an iMac11,1 (late 2009, Radeon HD 4850) the internal 2560×1440 panel stays black on Windows 11 when Windows boots in UEFI mode, with any driver. It lights up when Windows boots in **legacy BIOS (CSM)** mode — like Boot Camp did in 2009 — with Apple's ATI driver **8.812** from Boot Camp 4. The old MacHALDriver (6.200.1.5 / 6.200.1.7) bluescreens Windows 11 with `0x10D WDF_VIOLATION`; **MacHALDriver 6.1.7500.0** from a 2019+ Boot Camp 6.1 package works and brings back brightness control and the Startup Disk setting. Scripts and docs are in Spanish. Only tested on an iMac11,1; other 2009–2010 iMacs with AMD graphics (HD 4670, HD 5670, HD 5750) may benefit too — see *Modelos posiblemente compatibles* and please report results in an issue.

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

## Modelos posiblemente compatibles (sin probar)

Todo esto se probó **solo en un iMac11,1**. Esta sección dice qué otros Mac **podrían** beneficiarse, según los identificadores de hardware que aceptan los drivers. Los modelos de Mac de cada tarjeta son orientativos: compruébalo con el identificador de tu equipo (*Administrador de dispositivos → Propiedades → Detalles → Id. de hardware*).

### Driver de video ATI 8.812 (`C7116524.inf`)

| Id. de hardware | Tarjeta | Mac donde suele ir (orientativo) |
|---|---|---|
| `PCI\VEN_1002&DEV_944A&SUBSYS_00B5106B` | Mobility Radeon HD 4850 | **iMac11,1** (27", finales de 2009) ✅ **probado** |
| `PCI\VEN_1002&DEV_9488&SUBSYS_00B6106B` | Radeon HD 4670 | iMac de finales de 2009 / 2010 (iMac10,1, iMac11,2) |
| `PCI\VEN_1002&DEV_68C0&SUBSYS_00D2106B` | Radeon HD 5670 | iMac de mediados de 2010 (iMac11,2, iMac11,3) |
| `PCI\VEN_1002&DEV_68A1&SUBSYS_00CC106B` | Radeon HD 5750 | iMac 27" de mediados de 2010 (iMac11,3) |
| `PCI\VEN_1002&DEV_9553&SUBSYS_00B7106B` | Radeon HD 4570 | — |
| `PCI\VEN_1002&DEV_94C8&SUBSYS_0084106B` | Mobility Radeon HD 2400 XT | iMac de 2007 |
| `PCI\VEN_1002&DEV_9583&SUBSYS_0083106B` | Mobility Radeon HD 2600 XT | iMac de 2007–2008 |
| `PCI\VEN_1002&DEV_9588&SUBSYS_00A6106B` | Radeon HD 2600 XT | Mac Pro (2008) |
| `PCI\VEN_1002&DEV_9440&SUBSYS_00B2106B` | Radeon HD 4800 Series | Mac Pro (2009) |
| `PCI\VEN_1002&DEV_68B8&SUBSYS_00CF106B` | Radeon HD 5700 Series | Mac Pro (2010) |
| `PCI\VEN_1002&DEV_6898&SUBSYS_00D0106B` | Radeon HD 5800 Series | Mac Pro (2010) |

Los candidatos más probables son los **iMac de 2009–2010 con gráfica AMD**: misma familia de driver y misma pantalla interna por DisplayPort. Los Mac Pro no tienen pantalla interna, así que el problema del *Link B* no les afecta.

### El resto de piezas

| Pieza | Dónde podría servir |
|---|---|
| **Arranque BIOS/Legacy** (script 01) | Hasta 2012–2013, Apple instalaba Windows **siempre** en modo BIOS y sus drivers lo daban por hecho. Probablemente ayuda en Mac de 2009–2011 con problemas de video en Windows 11 instalado en UEFI. |
| **Audio Cirrus** (`cs420x.inf`) | Acepta 33 variantes de Apple del chip Cirrus Logic 4206/4207 (`HDAUDIO\FUNC_01&VEN_1013&DEV_4206&SUBSYS_106Bxxxx`), presente en muchos iMac, MacBook Pro y Mac mini de 2009–2011. |
| **MacHALDriver 6.1.7500** | Habla con el SMC, común a los Mac Intel de esa época. Podría evitar la pantalla azul `0x10D WDF_VIOLATION` en cualquier Mac anterior a 2012 con Windows 10 1903+ o Windows 11. |
| **BrilloiMac** | Donde el Panel de Boot Camp tenga la pestaña **Brillo** (normalmente iMac). En los MacBook el brillo suele controlarlo ya el driver de gráficos. |

**¿Lo probaste en otro Mac?** Abre un *issue* indicando el modelo (`iMacXX,X`), la tarjeta gráfica y qué funcionó y qué no, y lo añadimos a esta tabla.

## Estado

Probado el 3 de diciembre de 2026 en un iMac11,1 con Windows 11 IoT Enterprise LTSC 2024 (24H2), disco interno de 250 GB. El procedimiento se hizo a mano sobre una instalación existente; los scripts de este repositorio son la versión ordenada y generalizada de esos pasos y **no se han probado todavía en una reinstalación desde cero**. Si los usas, lee cada script antes de ejecutarlo.

## Licencia

El código de este repositorio (scripts y `BrilloiMac`) está bajo licencia MIT. Los drivers y programas de Apple, AMD/ATI y Cirrus Logic **no se incluyen**: son de sus respectivos dueños y se descargan de los servidores públicos de Apple con el script 00.
