# 3. De dónde sale cada driver

Todo viene del catálogo público de actualizaciones de Apple (el mismo que usan Boot Camp y herramientas como Brigadier). El script [`00-descargar-drivers-apple.ps1`](../scripts/00-descargar-drivers-apple.ps1) lo hace solo; esta tabla es para hacerlo a mano o comprobarlo.

| Driver | Versión | Paquete de Apple | Ruta dentro del paquete |
|---|---|---|---|
| Video ATI (HD 4850 del iMac11,1) | 8.812.0.0000 | `041-84868` (Boot Camp 4.0.4033, 603 MB) | `Drivers\ATI\ATIGraphicsSetup.exe` → `Packages\Drivers\Display\W76A_INF\C7116524.inf` |
| Audio Cirrus Logic CS4206A | 6.6001.1.30 | `041-84868` | `Drivers\Cirrus\CirrusAudio64.exe` → `cs420x.inf` |
| AppleNull (SMC, retroiluminación) | — | `041-84868` | `Drivers\Apple\x64\AppleNullDriver64.exe` → `AppleNull64.inf` |
| Panel de control de Boot Camp | 4.0.4033 | `041-84868` | `Drivers\Apple\BootCamp64.msi` (usar con el script 04) |
| **MacHALDriver** | **6.1.7500.0** | `061-97204` (Boot Camp 6.1 para iMac 2017–2019, 663 MB) | `BootCamp\Drivers\Apple\AppleHAL\MacHALDriver.sys` |

URL de los paquetes (públicas, servidor `swcdn.apple.com`):

- `041-84868`: `http://swcdn.apple.com/content/downloads/57/55/041-84868-A_402D0DFI39/6uz8hhgtd4b87t00mrq0uihiop5ivumsbk/BootCampESD.pkg`
- `061-97204`: `http://swcdn.apple.com/content/downloads/48/61/061-97204/zjcotww2iqibyvy6wbx3q9d50ca4lhig85/BootCampESD.pkg`

Cada `BootCampESD.pkg` se abre con 7-Zip en tres capas: `BootCampESD.pkg` → `Payload~` → `Library/Application Support/BootCamp/WindowsSupport.dmg` → contenido. Los `.exe` de drivers de Apple/ATI/Cirrus también se abren con 7-Zip.

## Lo que NO sirve

- `MacHALDriver.sys` **6.200.1.5** (dentro de `BootCamp64.msi` de Boot Camp 4) y **6.200.1.7** (Boot Camp 5.1.5621): pantalla azul `0x10D` en Windows 11.
- Boot Camp 5.1.5621: no incluye driver para `DEV_944A`; su `ATIGraphicsLegacy` es para HD 5000 y posteriores.
- Driver de Windows Update 8.970.100.9001: se instala, pero la pantalla interna queda negra (al menos en UEFI).

## Comprobaciones

- `C7116524.inf` debe mencionar `DEV_944A&SUBSYS_00B5106B`.
- `MacHALDriver.sys` 6.1.7500.0 está firmado por *Microsoft Windows Hardware Compatibility Publisher*:

  ```powershell
  (Get-Item .\MacHALDriver.sys).VersionInfo.FileVersion
  Get-AuthenticodeSignature .\MacHALDriver.sys | Format-List Status, SignerCertificate
  ```
