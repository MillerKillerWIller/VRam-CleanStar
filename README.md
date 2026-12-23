<img width="1231" height="770" alt="Unbenannt" src="https://github.com/user-attachments/assets/622add3b-6e03-4059-9e71-0acb45074541" />

# VRAM-CleanStar – GPU- & VRAM-Optimizer (Extreme Edition)

[Deutsch](#vram-cleanstar--gpu---vram-optimizer-extreme-edition) | [English](#english)

VRAM-CleanStar ist ein kostenloses, lokales Windows-Werkzeug (PowerShell 5.1+ / PowerShell 7), das den GPU-Speicherverbrauch pro Prozess und pro Grafikkarte misst, unnötige GPU-Verbraucher erkennt und nach ausdrücklicher Bestätigung sicher schließen kann. Es arbeitet vollständig offline, ohne Installation weiterer Software und ohne Systemeingriffe wie das Deaktivieren von Diensten, Treibern oder Registry-Optimierungen.

**Kernaussage:** VRAM-CleanStar gibt keinen VRAM „frei“, den Windows oder ein laufendes Programm noch benötigt. Es misst ehrlich, schließt nur ausdrücklich freigegebene Benutzerprogramme und zeigt den tatsächlich gemessenen Vorher-/Nachher-Unterschied. RAM-, Temp- oder Cache-Bereinigung wird bewusst nicht als VRAM-Freigabe angeboten.

---

## VRAM-CleanStar Lite+ (Windows Forms App)

Zusätzlich zur PowerShell-Version steht eine native **VB.NET WinForms-Anwendung** (`VRAMCleanStarLite.exe`) zur Verfügung:

- **Ein-Klick-Scan**: GPU-Adapter erkennen, Prozesse mit VRAM-Nutzung ≥ Schwellwert listen
- **Aggressive Logik**: Alles ist schließbar außer Windows-Kern, Treiber, Sicherheit, eigene Prozesse, erkannte Spiele
- **Split-View**: Oben schließbare Prozesse (mit Checkboxes), unten geschützte Prozesse mit Grund
- **Modernes Dark-Mode UI** (nativ, keine externen Libraries):
  - TableLayoutPanel/FlowLayoutPanel für responsives Layout
  - OwnerDraw ListView: Zebra-Striping, Hover-Highlight, VRAM-ProgressBar in Zellen
  - Abgerundete Buttons mit Hover/Pressed-States
  - Stat-Badges im Footer (Schließbar/Geschützt) + Status-Text + Aktionsbuttons
- **GPU-Daten**: Performance Counter "GPU Process Memory" + WMI/CIM für Adapter-Namen
- **Schutzlisten**: Eingebaute HashSets für Windows-System, AMD/NVIDIA/Intel-Treiber, Spiele (Namen + Pfad-Regeln)
- **Build**: .NET Framework 4.8, `dotnet build` oder `MSBuild`, Icon `VramClear.ico`
- **Start**: `bin\Release\VRAMCleanStarLite.exe` (Admin empfohlen für vollständige Prozesssicht)

---

## 1. Dateien

### PowerShell Version (Extreme Edition)

| Datei | Zweck |
|---|---|
| `VRAM-CleanStar.bat` | Startet die Anwendung per Doppelklick in der Konsole. |
| `VRAM-CleanStar.ps1` | Hauptprogramm: Menü, Abläufe, Anzeige, CLI-Schalter. |
| `VRAM-CleanStar.Core.psm1` | Technischer Kern: Messung, Analyse, Schutz, Schließen, Vergleich, Diagnose. |
| `VRAM-CleanStar.Catalog.psm1` | App-Katalog, Schutzlisten, Spiel-Erkennung, Profile, Browser-Hinweise. |
| `VRAM-CleanStar.config.json` | Konfiguration (Einstellungen, Profile, eigene Listen). |
| `Tests\Test-VramCleanStar.ps1` | Testskript (Unit-, Live- und kontrollierter Prozesstest). |
| `logs\` | Wird automatisch angelegt: Protokolle und letzter Vergleich (`vram-cleanstar_last-comparison.json`). |

### WinForms Version (Lite+)

| Datei | Zweck |
|---|---|
| `VRAMCleanStarLite.vbproj` | VB.NET Projekt (.NET Framework 4.8, WinForms) |
| `Program.vb` | Entry Point (STAThread, EnableVisualStyles) |
| `MainForm.vb` / `MainForm.Designer.vb` | Hauptformular + Designer (Split-View, Listen, Footer) |
| `Models.vb` | `ProcessInfo`, `ScanResult` DTOs |
| `ProcessScanner.vb` | Scan/Close-Logik, GPU Counter, Schutzlisten |
| `UiThemeHelper.vb` | Zentrale Theme-Klasse (Farben, Fonts, OwnerDraw, Rounded Buttons) |
| `VramClear.ico` | Anwendungs-Icon |

Die Dateien müssen zusammen in einem Ordner liegen. Der Ordner kann beliebig umbenannt oder verschoben werden.

---

## 2. Voraussetzungen und Installation

### PowerShell Version (Extreme Edition)

- **Windows 10 oder Windows 11** (getestet auf Windows 10 Pro 19045).
- **Windows PowerShell 5.1** (in Windows enthalten) oder PowerShell 7. Es wird nichts installiert.
- **Keine Internetverbindung** nötig.
- **Administratorrechte sind optional.** Ohne Admin funktionieren Analyse, Messung, Diagnose und das Schließen eigener Benutzerprogramme. Bei Prozessen, die mit erhöhten Rechten laufen, sind Pfad oder Startzeit teilweise nicht lesbar; solche Prozesse werden standardmäßig geschützt und nicht beendet.
- Keine Abhängigkeit von nvidia-smi, xpu-smi, amd-smi oder anderen Herstellertools. WDDM-Performance-Counter und DXGI bilden die Hauptquelle; Herstellertools werden nur ergänzend genutzt, wenn sie bereits vorhanden sind.

**Installation:** Ordner `Extrem` z. B. nach `C:\Tools\VRAM-CleanStar` kopieren, fertig. Es werden keine Dienste installiert und keine Autostart-Einträge angelegt.

**Start:**

1. `VRAM-CleanStar.bat` doppelklicken (führt die PowerShell mit `-ExecutionPolicy Bypass` nur für dieses Skript aus).
2. Alternativ in einer Konsole:
   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Pfad\zu\VRAM-CleanStar.ps1"
   ```
   Die Batch-Datei reicht alle Parameter durch, z. B. `VRAM-CleanStar.bat -Analyze`.

Hinweis: Wird die `.ps1` direkt per Rechtsklick „Mit PowerShell ausführen“ gestartet, kann die Windows-ExecutionPolicy das Skript blockieren. Dann die `.bat` verwenden.

### WinForms Version (Lite+)

- **Windows 10 oder Windows 11** (.NET Framework 4.8 ist standardmäßig enthalten).
- **Keine Installation** – portable `VRAMCleanStarLite.exe` aus `bin\Release`.
- **Administratorrechte empfohlen** für vollständige Prozesssicht (Pfade, VRAM aller Prozesse).
- **Build** (optional):
  ```cmd
  C:\Windows\Microsoft.NET\Framework\v4.0.30319\MSBuild.exe VRAMCleanStarLite.vbproj /p:Configuration=Release
  ```
  oder mit .NET SDK:
  ```cmd
  dotnet build VRAMCleanStarLite.vbproj -c Release
  ```
- **Start:** `bin\Release\VRAMCleanStarLite.exe` doppelklicken.

**Bedienung:**
1. **Min. VRAM (MB)** setzen (Default 50 MB) – Prozesse darunter werden ausgeblendet.
2. **SCAN** klicken – GPU-Adapter werden erkannt, Prozesse mit VRAM ≥ Schwellwert gelistet.
3. **Obere Liste** (Schließbare Prozesse): Checkboxen setzen für gezieltes Beenden.
4. **Untere Liste** (Geschützte Prozesse): Nur Anzeige mit Grund (Windows/Treiber/Sicherheit/Spiel/Eigener Prozess).
5. **Buttons**: `AUSGEWÄHLTE` (nur markierte) oder `ALLES SCHLIESSEN` (alle schließbaren) – mit Bestätigungsdialog.
6. Nach Schließen: Automatischer Rescan, Status zeigt freigegebenen VRAM.

---

## 3. Sicherheitskonzept

Systemstabilität hat Vorrang vor ein paar Megabyte VRAM.

- **Integrierte Schutzliste plus Muster:** Windows-Kernprozesse, Dienste, Sicherheitsprozesse (Defender), Desktop Window Manager, Explorer, Audio-/Eingabedienste, Grafiktreiber- und Herstellerprozesse (AMD, NVIDIA, Intel), Xbox Game Bar, WebView2, der eigene Prozess und seine Parent-Kette sind immer geschützt.
- **Unbekannte Prozesse sind standardmäßig geschützt.** Nur Apps aus dem eingebauten Katalog oder ausdrücklich vom Benutzer freigegebene Prozesse (`AllowedApps`, Menü [12]) sind Kandidaten.
- **Spiele werden nie beendet.** Erkannt werden Spiele über Namen, `-Win64-Shipping`/`-Win32-Shipping`-Muster, Spielverzeichnisse (Steam, Epic, GOG, Ubisoft, EA, Xbox, Riot, Battle.net, Rockstar, itch, `\Games\`, …) und als Vorsichtsmaßnahme bei Vollbild-Fenstern mit hoher dedizierter VRAM-Nutzung.
- **Andere Windows-Sitzungen**, Prozesse unter `%SystemRoot%`, `\WindowsApps\` oder `\SystemApps\` sowie Prozesse ohne lesbaren Pfad werden nicht angefasst.
- **Vor jeder Aktion wird erneut geprüft:** Prozess-ID, Prozessname, Startzeit und Sitzung müssen exakt zur Analyse passen. Zusätzlich wird die Schutzklassifikation frisch ausgewertet (inkl. Spiel-Erkennung). Schlägt eine Prüfung fehl, wird der Prozess übersprungen und protokolliert.
- **Zweistufiges Schließen:** Zuerst regulär über `CloseMainWindow()` (der Prozess kann speichern/nachfragen), danach Wartezeit (`GracefulTimeoutSec`). Nur für übrig gebliebene Prozesse kann nach ausdrücklicher Bestätigung erzwungen werden (`Stop-Process -Id -Force`). Bei `RequireDoubleConfirmForForce = true` ist eine zweite Warnung nötig.
- **Kein `taskkill /F /T`, kein Prozessbaum-Kill, kein Beenden von Diensten oder Treibern.** Es werden keine Registry-Werte, Auslagerungsdateien, Sicherheitsfunktionen oder Systemdienste geändert.
- **Keine Browser-Tabs oder einzelnen Kindprozesse werden gezielt abgeschossen.** Geschlossen wird eine vom Benutzer gewählte Browser-Gruppe regulär über das Fenster; übrig bleibende Hintergrundprozesse werden nur nach separater Bestätigung erzwungen.
- **Schutz gewinnt:** Steht ein Name gleichzeitig in `AllowedApps` und `ProtectedApps` oder greift eine integrierte Schutzregel, bleibt der Prozess geschützt.
- **Konfigurationsspeicherung ist atomar** (temporäre Datei + Replace/Move) und UTF-8 ohne BOM.

---

## 4. Messung: was erhoben wird

**Quellen:**

1. **Primär: WMI-Performance-Klassen** `Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory`, `..._GPUAdapterMemory`, `..._GPUEngine`.
2. **Fallback: `Get-Counter`** auf `\GPU Process Memory(*)\Dedicated Usage|Shared Usage`, `\GPU Adapter Memory(*)\Dedicated Usage|Shared Usage`, `\GPU Engine(*)\Utilization Percentage`.
3. **Adapter-Gesamtdaten: DXGI** (`CreateDXGIFactory1`/`EnumAdapters1`) mit LUID, Hersteller-/Geräte-ID, nutzbarem dediziertem VRAM (`DedicatedVideoMemory`), Shared-Limit und Software-Flag. Fallback: CIM (`Win32_VideoController`) + Registry (`qwMemorySize`).
4. Engine-Auslastung pro Prozess und Adapter aus `GPU Engine` (Summierung pro Engine-Instanz, Deckelung auf 100 % pro Prozess).

**Wichtig:**

- **Dediziert** = `DedicatedUsage` (echter lokaler VRAM). **Shared** = `SharedUsage` (Auslagerung in Systemspeicher). **LocalUsage** wird nicht als dediziert fehlinterpretiert.
- **Mehrere Instanzen/GPUs:** Prozessdaten werden pro `PID + LUID + phys` dedupliziert und anschließend pro PID summiert. Adapterdaten werden pro `LUID + phys` dedupliziert. So entsteht keine Doppelzählung, auch wenn ein Prozess auf mehreren GPUs oder mit mehreren Kontexten läuft.
- Adapter-Gesamtsummen nutzen Hardware-Adapter (Software-Adapter wie „Microsoft Basic Render Driver“ werden separat angezeigt und nicht in die Summe eingerechnet).
- **Reservierter Overhead:** `Adapter belegt − Summe der Prozess-Dedicated-Werte` zeigt Treiber-/Kernel-/Sitzungsreservierungen. Windows und Grafiktreiber reservieren dynamisch; die Summe kann daher von der Prozesssumme abweichen.
- Bei fehlenden Performance-Countern oder deaktivierten GPU-Zählern erscheint eine klare Fehlermeldung; die Anwendung stürzt nicht ab. Adapterdaten aus DXGI bleiben nutzbar.
- Der LUID ändert sich pro Sitzung/Neustart. Adapter werden im Programm über den LUID zugeordnet.

**Vorher/Nachher:** Jede Bereinigung erstellt einen Vorher-Snapshot, misst nach dem Schließen erneut (`MeasurementSettleMs` Wartezeit) und berechnet:

- Dediziert gesamt/belegt/frei und Shared belegt vorher/nachher.
- Veränderung in MB und Prozent (bezogen auf den belegten dedizierten Speicher).
- Geschätzte Freigabe (Summe der VRAM-Werte geschlossener Prozesse aus dem Vorher-Snapshot) und **tatsächlich gemessene** Freigabe (Differenz der Adapter-Gesamtsummen).
- Aufschlüsselung je Adapter und Liste der geschlossenen Prozesse mit Methode (`Regulaer` / `Erzwungen`).
- Der letzte Vergleich wird unter `logs\vram-cleanstar_last-comparison.json` gespeichert und ist über Menü [14] abrufbar.

**Grenzen der Messung:** Die tatsächliche Freigabe kann geringer sein als die geschätzte, weil der Treiber Speicher puffert oder andere Prozesse gleichzeitig VRAM belegen. Es wird nie eine garantierte Freigabe zugesagt.

---

## 5. Bedienung – Hauptmenü

| Auswahl | Funktion |
|---|---|
| `[1]` | Vollständige GPU-/VRAM-Analyse: Adaptertabelle, Summen, Prozesse ab `MinReportMB`, laufende Spiele, freigegebene Apps, HAGS-Status. |
| `[2]` | Größte VRAM-Verbraucher (Anzahl `TopCount`), inkl. dediziert/Shared/GPU-Auslastung und Status. |
| `[3]` | Sichere VRAM-Bereinigung mit Profil **Safe** (nur eindeutig unkritische Apps). |
| `[4]` | Gaming-Modus mit Profil **Gaming** (Hintergrundprogramme schließen, Spiele schützen, Launcher nur bei laufendem Spiel). |
| `[5]` | Browser-Bereinigung: Browser-Übersicht, Hintergrundprozesse, Hinweise zu Hardwarebeschleunigung/Hintergrundbetrieb, Schließen nur nach Bestätigung. |
| `[6]` | Hintergrundprogramme analysieren (freigegebene Apps außer Browser), optional bereinigen. |
| `[7]` | Overlays und Aufnahmeprogramme erkennen (inkl. geschützter Komponenten wie Xbox Game Bar, NVIDIA Overlay, AMD Overlay). |
| `[8]` | GPU-Optimierungsempfehlungen (datenbasiert, ohne automatische Systemänderungen). |
| `[9]` | AMD-GPU-Diagnose (Adapter, Treiber, LUID, Nutzung, Top-Prozesse je Adapter, HAGS, TDR-Ereignisse, optionale Tools). |
| `[10]` | NVIDIA-GPU-Diagnose (wie [9], zusätzlich optional `nvidia-smi`). |
| `[11]` | Intel-GPU-Diagnose (wie [9], zusätzlich optional `xpu-smi`). |
| `[12]` | Benutzerdefinierte Prozessliste (`AllowedApps`) verwalten: hinzufügen, entfernen, leeren. |
| `[13]` | Geschützte Prozesse (`ProtectedApps`) verwalten: hinzufügen, entfernen, leeren, integrierte Schutzregeln anzeigen. |
| `[14]` | Letzten Vorher-/Nachher-Vergleich anzeigen; zusätzlich aktueller GPU-Stand. |
| `[15]` | Einstellungen: Schwellwerte, Timeouts, Force-Optionen, Log-Verzeichnis, Profile bearbeiten, aktives Profil wechseln. |
| `[16]` | Protokolle anzeigen (Logdateien auflisten, letzte 80 Zeilen). |
| `[0]` | Beenden. |

Jede Aktion ist implementiert; es gibt keine leeren Menüpunkte.

Bei Kandidatenlisten wählt man z. B. `1,3`, `2-4`, `a`/`alle` oder `0`/leer für Abbruch. Vor dem Schließen folgt immer eine Zusammenfassung mit Bestätigungsfrage (Standard: Nein).

---

## 6. Profile

| Profil | Verhalten |
|---|---|
| **Gaming** | Schwellwert 120 MB, Aktion `Close`, alle Kategorien inkl. benutzerdefinierter Apps. Launcher werden nur vorgeschlagen, wenn ein Spiel erkannt wurde. Spiele werden nie beendet. |
| **MaxVRAM** | Schwellwert 80 MB, Aktion `Suggest`, alle Kategorien; Launcher auch ohne Spiel. Vorschlagen statt automatisch schließen: das Programm fragt, ob interaktiv ausgewählt werden soll. |
| **Safe** | Schwellwert 250 MB, Aktion `Close`, nur Apps mit geradem sicheren Profil (Medien, Widgets, benutzerdefinierte Apps nur wenn als sicher markiert – Standard: benutzerdefinierte Apps werden hier nicht automatisch einbezogen). |
| **Custom** | Schwellwert 150 MB, Aktion `Suggest`; alle Felder über Menü [15] änderbar (Beschreibung, Schwelle, Aktion `Analyze`/`Suggest`/`Close`, Kategorien, Launcher-Regel, „nur sichere Apps“). |

Aktionen: `Analyze` = nur anzeigen; `Suggest` = Vorschlag, Rückfrage vor jeder Aktion; `Close` = Auswahl und reguläres Schließen nach Bestätigung.

---

## 7. Kommandozeile (CLI)

```text
VRAM-CleanStar.bat [-Analyze] [-Cleanup] [-Profile Gaming|MaxVRAM|Safe|Custom]
                   [-MinMB <MB>] [-ConfigPath <Datei>]
```

- `-Analyze`: führt die vollständige Analyse aus und beendet dann (Exitcode 0; 2 wenn keine GPU-Daten verfügbar).
- `-Cleanup`: führt den Bereinigungsablauf mit dem aktiven Profil (oder dem per `-Profile` gesetzten) aus. Interaktive Auswahl/Bestätigung bleibt aktiv.
- `-Analyze -Cleanup` sind kombinierbar.
- `-Profile`: überschreibt das aktive Profil für diese Sitzung (nicht gespeichert).
- `-MinMB`: überschreibt die Kandidaten-Schwelle für diese Sitzung (nicht gespeichert).
- `-ConfigPath`: verwendet eine andere Konfigurationsdatei.
- Exitcodes: 0 = OK, 1 = schwerwiegender Fehler, 2 = GPU-Daten nicht verfügbar, 3 = Module fehlen oder konnten nicht geladen werden.

---

## 8. Konfiguration (`VRAM-CleanStar.config.json`)

Fehlende oder ungültige Werte werden beim Laden gegen Standardwerte validiert und gemergt; Warnungen erscheinen in der Konsole. Listen werden normalisiert (Kleinschreibung, ohne `.exe`/Pfad, ohne Duplikate).

**Settings:**

| Schlüssel | Standard | Bedeutung |
|---|---|---|
| `MinReportMB` | 50 | Anzeige-Schwelle für Prozesse in der Analyse. |
| `MinCandidateMB` | 150 | Globale Schwelle (Profilwert hat Vorrang, sofern nicht per `-MinMB` überschrieben). |
| `TopCount` | 20 | Anzahl der Top-Verbraucher in Menü [2]. |
| `GracefulTimeoutSec` | 8 | Wartezeit nach `CloseMainWindow()` vor der Nachmessung/Force-Frage. |
| `MeasurementSettleMs` | 1500 | Wartezeit vor dem Nachher-Snapshot. |
| `AllowForceAfterConfirm` | true | Erzwungenes Beenden nach Bestätigung erlauben. |
| `RequireDoubleConfirmForForce` | true | Zweite Sicherheitsabfrage vor Force. |
| `ShowWindowTitles` | true | Fenstertitel in Listen anzeigen. |
| `LogDirectory` | `logs` | Relativ zum Programmordner oder absoluter Pfad. |

**Profile:** `Gaming`, `MaxVRAM`, `Safe`, `Custom` mit `Description`, `MinCandidateMB`, `ActionMode` (`Analyze`/`Suggest`/`Close`), `IncludeCategories`, `RequireGameForLaunchers`, `OnlySafeProfileApps`.

**Listen:**

- `AllowedApps`: ausdrücklich freigegebene Prozessnamen. Nur eintragen, was man wirklich schließen darf. Unbekannte Apps werden erst dadurch Kandidaten.
- `ProtectedApps`: zusätzliche geschützte Prozessnamen (haben Vorrang).
- `GameProcesses`: zusätzliche Spiel-Prozessnamen für die Spiel-Erkennung.
- `ActiveProfile`: Standardprofil beim Start.

**Kategorien:** `Browser`, `Messenger`, `Launcher`, `Media`, `OverlayCapture`, `RgbMonitoring`, `Widget`, `Utility`, `Benutzerdefiniert`.

---

## 9. Katalog (Auszug)

Der eingebaute Katalog umfasst rund 161 erkannte Anwendungen und Komponenten:

- **Browser:** Chrome, Edge, Firefox, Brave, Opera, Opera GX, Vivaldi, Chromium, Yandex, Waterfox, LibreWolf, Floorp, Arc, Zen.
- **Messenger:** Discord (inkl. PTB/Canary), Slack, Teams (klassisch/neu), WhatsApp, Telegram, Signal, Skype, Zoom, Webex, Viber, LINE, Element, Mattermost, Guilded, TeamSpeak, Mumble.
- **Launcher:** Steam, Epic Games Launcher, Battle.net, Ubisoft Connect, EA App, Origin, GOG Galaxy, Riot Client, Xbox App, Bethesda.net, Rockstar Games Launcher, itch.io, Playnite, Heroic, Amazon Games.
- **Medien:** Spotify, iTunes, Apple Music, VLC, mpv, PotPlayer, foobar2000, AIMP, Winamp, MusicBee, TIDAL, Deezer, Amazon Music, Plex, Kodi, Stremio, MPC-HC/MPC-BE.
- **Overlay/Aufnahme:** OBS Studio, Streamlabs, Medal, Overwolf, Outplayed, ShareX, ScreenToGif, Bandicam, Fraps, XSplit, RivaTuner Statistics Server (RTSS), NVIDIA Broadcast.
- **RGB/Monitoring:** Corsair iCUE, Logitech G HUB, Armoury Crate, ASUS Aura, Razer Synapse, NZXT CAM, HWiNFO, MSI Afterburner, GPU-Z, Open/LibreHardwareMonitor, Core Temp, CPUID HWMonitor, SignalRGB, OpenRGB, FireStorm, TRIXX.
- **Widgets:** Wallpaper Engine, Rainmeter, Lively Wallpaper, TranslucentTB.
- **Geschützt (Hersteller/System) – nie Kandidaten:** AMD Radeon Software/AMDRSServ/AMD Overlay/atiesrxx u. a., NVIDIA App/Container/NVIDIA Share/Overlay, Intel Graphics Software/Command Center/igfx-Dienste, Xbox Game Bar-Komponenten, Microsoft Edge WebView2.
- **Geschützt (System):** u. a. `System`, `csrss`, `dwm`, `explorer`, `lsass`, `winlogon`, `services`, `svchost`, `SearchHost`, `MsMpEng`, `SecurityHealthService`, `audiodg`, `WUDFHost`, Eingabe-/Audio-Treiberprozesse (Realtek, Nahimic, Synaptics/ELAN) sowie Muster für AMD/NVIDIA/Intel/Radeon/igfx/RTK/Nahimic/SynTP.

**Wichtig:** Die Schutzmuster schützen auch unbekannte Treiberprozesse dieser Hersteller. Unbekannte Anwendungen, die nicht im Katalog stehen, werden nicht automatisch als sicher eingestuft.

---

## 10. Hersteller-Diagnose ([9]–[11])

- Anzeige passender Adapter aus DXGI/CIM/Registry: Name, Hersteller, Geräte-ID, Treiberversion/-datum, PNP-ID, LUID, dediziertes/Shared-Limit, Status.
- Aktuelle Nutzung aus dem WDDM-Snapshot und Top-Prozesse je Adapter (anhand LUID).
- HAGS-Status (Hardwarebeschleunigte GPU-Planung, nur gelesen).
- TDR-Ereignisse (Windows-Systemprotokoll, Ereignis-ID 4101, letzte 7 Tage; read-only).
- **Optionale Tools** (werden nur genutzt, wenn sie bereits installiert sind):
  - NVIDIA: `nvidia-smi --query-gpu=index,name,driver_version,memory.total,memory.used,memory.free,utilization.gpu,temperature.gpu,power.draw --format=csv,noheader,nounits` (Timeout 8 s).
  - Intel: `xpu-smi discovery` (Timeout 8 s).
  - AMD: `amd-smi --version` (falls vorhanden); sonst Hinweis auf WDDM-Counter/ADLX und Status der Radeon-Software.
- Fehlt ein Tool, gibt es einen klaren Hinweis – kein Fehler, keine Installation, kein Download.

---

## 11. Empfehlungen ([8]) – bewusst nur Hinweise

Die Empfehlungen werden aus den aktuellen Daten erzeugt, z. B.:

- VRAM-Druck (frei < 10 % oder < 512 MB = hoch; < 25 % = mittel), starke Shared-Nutzung.
- Größte freigegebene Apps und Browser mit hohem Verbrauch.
- Laufende Spiele (geschützt), nicht mehr benötigte Launcher, Overlays/Aufnahmen, RGB-/Monitoring-/Widget-Programme.
- Windows Game Bar/Game DVR: falls `AppCaptureEnabled` aktiv ist, Hinweis auf „Einstellungen → Gaming → Aufnahmen“ (nur gelesen, nichts geändert).
- HAGS-Status als Information (HAGS kann Latenz verbessern und leicht andere VRAM-Reservierung haben; keine automatische Änderung).
- Mehrere Grafikkarten: Hinweis auf Windows-Grafikeinstellungen je App.
- Treiberalter > 12 Monate: Hinweis auf Hersteller-Update.
- Ehrlichkeitshinweis: kein RAM-/Temp-/Cache-Cleaner; manueller Treiber-Reset (`Win+Strg+Umschalt+B`) ist kein VRAM-Cleaner und wird nicht automatisiert.

Alle Empfehlungen sind reine Hinweise. Das Programm ändert keine Registry, keine Dienste und keine Treiber.

---

## 12. Protokolle

- Täglich eine Datei: `logs\vram-cleanstar_JJJJ-MM-TT.log` (UTF-8 ohne BOM).
- Einträge mit Zeitstempel und Stufe `INFO`, `WARN`, `ERROR`, `ACTION`, `DEBUG`.
- Aktionen (`CloseMainWindow`, reguläres Beenden, erzwungenes Beenden, übersprungene Prozesse) werden mit PID, Name und Grund protokolliert.
- Menü [16] zeigt die Logdateien und die letzten 80 Zeilen; der letzte Vergleich liegt als JSON im gleichen Ordner.
- Schlägt das konfigurierte Log-Verzeichnis fehl, wird auf `%LOCALAPPDATA%\VRAM-CleanStar\logs` (Modul) bzw. `%TEMP%\vram-cleanstar-logs` (Hauptskript) ausgewichen.

---

## 13. Was VRAM-CleanStar bewusst nicht tut

- Kein „RAM leeren“, keine Temp-/Cache-Bereinigung als angebliche VRAM-Freigabe.
- Kein Deaktivieren oder Beenden von Diensten, Treibern oder Windows-Sicherheitsfunktionen.
- Keine Änderung von Registry, Auslagerungsdatei, Treibern oder Systemeinstellungen.
- Kein `taskkill /F /T`, kein pauschales Beenden von Prozessbäumen, keine Schwellwert-Auto-Kills.
- Kein Beenden von Spielen, keine automatische Änderung von Browser-Einstellungen (Hardwarebeschleunigung wird nur empfohlen).
- Keine automatische Treiber-/Tool-Installation, kein Internetzugriff, keine Telemetrie.
- Keine versteckten Hintergrundaktionen: jede Bereinigung erfordert Auswahl und Bestätigung; Force erfordert zusätzliche Bestätigung(en).

---

## 14. Fehlerbehebung

| Symptom | Ursache / Lösung |
|---|---|
| „GPU-Leistungsindikatoren nicht verfügbar“ | GPU-Zähler deaktiviert/keine WDDM-2+-Treiber oder WMI defekt. `Get-Counter -ListSet 'GPU Process Memory'` prüfen; Adapterdaten aus DXGI bleiben sichtbar. Exitcode 2 bei `-Analyze`. |
| Prozess erscheint als „GESCHÜTZT (Pfad nicht lesbar)“ | Prozess läuft erhöht; optional als Admin starten oder Prozess in `AllowedApps` aufnehmen (Pfadprüfung bleibt bei nicht lesbarem Pfad als Schutz bestehen). |
| Prozess lässt sich nicht schließen | Kein Hauptfenster (Hintergrundprozess) oder reagiert nicht. Regulär wird nur `CloseMainWindow` genutzt; Force nur nach Bestätigung. |
| Konfiguration wird ignoriert | JSON beschädigt oder falsche Werte; Warnung in der Konsole beachten. Es werden Standardwerte gemergt, die Datei wird nicht ungefragt überschrieben. |
| Batch startet nicht | PowerShell-Pfad/Ordner prüfen; Skripte müssen im gleichen Ordner wie die `.bat` liegen. |
| „Modul nicht gefunden“ | Alle drei Dateien (`VRAM-CleanStar.ps1`, `.Core.psm1`, `.Catalog.psm1`) müssen im gleichen Ordner liegen. |
| Log-Verzeichnis nicht beschreibbar | `LogDirectory` in Menü [15] ändern; Fallback auf `%LOCALAPPDATA%` oder `%TEMP%`. |

---

## 15. Teststatus (ehrlich)

**Stand:** 23.12.2026

**Auf der Entwicklungsmaschine tatsächlich ausgeführt:**

- Windows 10 Pro 19045, 64-Bit, PowerShell 5.1 (kein pwsh installiert), AMD Radeon RX 6650 XT (Treiber 32.0.21045.29003).
- `Tests\Test-VramCleanStar.ps1`: **23 von 23 Tests bestanden, 0 fehlgeschlagen, 0 übersprungen** (Exitcode 0).
  - AST-Syntaxprüfung aller `.ps1`/`.psm1`.
  - Unit-Tests: Katalog (161 Einträge), Schutzmuster, Config-Merge/Speichern/Laden (Temp), Prozessnamen, Instanz-Parser, Auswahlparser, Schutzklassifikation, Spiel-Erkennung, Profilgruppen, Browser-Übersicht, Vergleichsmathematik.
  - Live-Tests: DXGI/CIM-Adapter, WMI-Snapshot, `Get-Counter`-Fallback (frischer Vergleich, Toleranz 128 MB), Prozessanalyse, Empfehlungen, TDR-Abfrage.
  - Kontrollierter Prozesstest mit Kopie von `ping.exe`: Schutzprüfungen (falsche Startzeit, falscher Name, falsche Sitzung, nicht freigegeben → übersprungen), reguläres Schließen ohne Fenster (`NoWindow`/`Remaining`), Force-Schließen nur nach Freigabe und erneuter Prüfung.
  - Kontrollierter GUI-Test mit Kopie von `mspaint.exe`: `CloseMainWindow` schließt das Testfenster regulär.
- `-Analyze` per CLI (Start-Process, umgeleitete Ausgabe): Adapterquelle DXGI, Datenquelle WMI, vollständige Ausgabe ohne Fehler.
- Menü-Smoke-Tests mit umgeleiteter Eingabe und **temporärer Konfiguration**:
  - Frühere Runde: `[1]`, `[2]`, `[7]`, `[8]`, `[9]`, `[10]`, `[11]`, `[14]`, `[16]`, `[0]`.
  - Aktuelle Runde: `[5]` (Browser-Tabelle, Hintergrundprozesse, Hinweise, Kandidaten, Abbruch mit `0`), `[6]` (Riot Client als Hintergrundkandidat, Abbruch), `[12]`/`[13]` (Listenmenüs geöffnet, mit `0` zurück), `[14]` (Hinweis „Noch kein gespeicherter Vergleich“ + aktueller Stand), `[15]` (Einstellungsmenü mit allen 11 Punkten angezeigt, mit `0` zurück), `[16]` (Logdatei aus dem Temp-Log-Verzeichnis gelistet und letzte Zeilen gelesen), `[0]`.
  - Dabei gefundener und behobener Fehler: `-ConfigPath` wurde von einer Skriptinitialisierung überschrieben; nach Fix wird die Temp-Konfiguration samt Log-Verzeichnis korrekt verwendet.

**Nicht Ende-zu-Ende getestet bzw. offen:**

- **Listen-Änderungen und Einstellungsänderungen über das Menü**: Hinzufügen/Entfernen/Leeren/Speichern in `[12]`/`[13]` sowie Ändern/Speichern in `[15]` wurden noch nicht mit Eingaben durchgespielt. Die zugrunde liegenden Speicher-/Lade- und Validierungsfunktionen sind per Test abgedeckt.
- **Vollständiger Cleanup-Menüfluss mit echtem GPU-Verbraucher**: Ein Testlauf mit `-Cleanup` und einer temporären Konfiguration nutzte eine `mspaint.exe`-Kopie als freigegebene App; Paint erzeugt jedoch keine Zeilen in den GPU-Performance-Countern und erschien daher nicht als Kandidat (Abbruch mit „Keine Kandidaten vorhanden“, kein Vergleich gespeichert). Der UI-Ablauf Auswahl → Bestätigung → Graceful/Force → Nachher-Messung → Vergleichsanzeige ist über die Bausteine (Close-/Vergleichstests) und Code-Review abgedeckt, aber nicht mit einem real GPU-belegenden Dummy-Prozess über das Menü.
- **PowerShell 7 (`pwsh`)** – nicht installiert; Code ist auf PS 5.1+7-Kompatibilität ausgelegt, AST-Parse nur mit PS 5.1 geprüft.
- **Windows 11** – nicht verfügbar.
- **NVIDIA- und Intel-Grafikkarten** sowie optionale Tools (`nvidia-smi`, `xpu-smi`, `amd-smi`) – nicht vorhanden; Pfade sind implementiert, aber nicht gegen echte Hardware/Tools geprüft.
- **Mehr-GPU-Systeme** mit real gemischten Adaptern – Dedupe-Logik per Unit-Test abgedeckt, nicht auf realer Multi-GPU-Hardware.
- **Bekannte Feinheit:** `LeagueClientUxRender` ist als geschützte Spiel-Komponente eingestuft. Dadurch kann bei laufendem Riot-Client/League-Client „Laufende Spiele erkannt“ erscheinen und die Launcher-Regel des Gaming-Profils greifen. Das ist sicher (Überschutz), die Anzeige kann aber präzisiert werden.

---

## 16. Haftungshinweis

VRAM-CleanStar schließt nur Prozesse, die der Benutzer ausdrücklich auswählt und bestätigt. Ungespeicherte Daten in geschlossenen Anwendungen können verloren gehen. Die gemessene VRAM-Veränderung ist eine Momentaufnahme; Windows und Treiber verwalten Speicher dynamisch. Nutzung auf eigenes Risiko, insbesondere bei erzwungenem Beenden.

---

# English

VRAM-CleanStar is a free, local Windows tool (PowerShell 5.1+ / PowerShell 7) that measures GPU memory usage per process and per graphics card, identifies unnecessary GPU consumers, and can safely close them after explicit confirmation. It works completely offline, without installing additional software and without system interventions such as disabling services, drivers, or registry optimizations.

**Core Statement:** VRAM-CleanStar does not "free" VRAM that Windows or a running program still needs. It measures honestly, closes only explicitly released user programs, and shows the actually measured before/after difference. RAM, temp, or cache cleaning is deliberately not offered as VRAM release.

---

## VRAM-CleanStar Lite+ (Windows Forms App)

In addition to the PowerShell version, a native **VB.NET WinForms application** (`VRAMCleanStarLite.exe`) is available:

- **One-Click Scan**: Detect GPU adapters, list processes with VRAM usage ≥ threshold
- **Aggressive Logic**: Everything is closable except Windows core, drivers, security, own processes, detected games
- **Split View**: Top closable processes (with checkboxes), bottom protected processes with reason
- **Modern Dark Mode UI** (native, no external libraries):
  - TableLayoutPanel/FlowLayoutPanel for responsive layout
  - OwnerDraw ListView: Zebra striping, hover highlight, VRAM progress bar in cells
  - Rounded buttons with hover/pressed states
  - Stat badges in footer (Closable/Protected) + status text + action buttons
- **GPU Data**: Performance Counter "GPU Process Memory" + WMI/CIM for adapter names
- **Protection Lists**: Built-in HashSets for Windows system, AMD/NVIDIA/Intel drivers, games (names + path rules)
- **Build**: .NET Framework 4.8, `dotnet build` or `MSBuild`, Icon `VramClear.ico`
- **Start**: `bin\Release\VRAMCleanStarLite.exe` (Admin recommended for full process visibility)

---

## 1. Files

### PowerShell Version (Extreme Edition)

| File | Purpose |
|---|---|
| `VRAM-CleanStar.bat` | Launches the application via double-click in console. |
| `VRAM-CleanStar.ps1` | Main program: menu, workflows, display, CLI switches. |
| `VRAM-CleanStar.Core.psm1` | Technical core: measurement, analysis, protection, closing, comparison, diagnostics. |
| `VRAM-CleanStar.Catalog.psm1` | App catalog, protection lists, game detection, profiles, browser hints. |
| `VRAM-CleanStar.config.json` | Configuration (settings, profiles, custom lists). |
| `Tests\Test-VramCleanStar.ps1` | Test script (unit, live, and controlled process tests). |
| `logs\` | Created automatically: logs and last comparison (`vram-cleanstar_last-comparison.json`). |

### WinForms Version (Lite+)

| File | Purpose |
|---|---|
| `VRAMCleanStarLite.vbproj` | VB.NET project (.NET Framework 4.8, WinForms) |
| `Program.vb` | Entry Point (STAThread, EnableVisualStyles) |
| `MainForm.vb` / `MainForm.Designer.vb` | Main form + Designer (Split View, lists, footer) |
| `Models.vb` | `ProcessInfo`, `ScanResult` DTOs |
| `ProcessScanner.vb` | Scan/Close logic, GPU Counter, protection lists |
| `UiThemeHelper.vb` | Central theme class (colors, fonts, OwnerDraw, rounded buttons) |
| `VramClear.ico` | Application icon |

All files must reside in the same folder. The folder can be renamed or moved arbitrarily.

---

## 2. Prerequisites and Installation

### PowerShell Version (Extreme Edition)

- **Windows 10 or Windows 11** (tested on Windows 10 Pro 19045).
- **Windows PowerShell 5.1** (built into Windows) or PowerShell 7. Nothing is installed.
- **No internet connection** required.
- **Administrator rights are optional.** Without admin, analysis, measurement, diagnostics, and closing of own user programs work. For processes running with elevated rights, path or start time may be partially unreadable; such processes are protected by default and not terminated.
- No dependency on nvidia-smi, xpu-smi, amd-smi, or other vendor tools. WDDM performance counters and DXGI form the primary source; vendor tools are only used supplementally if already present.

**Installation:** Copy folder `Extrem` e.g. to `C:\Tools\VRAM-CleanStar`, done. No services are installed and no autostart entries are created.

**Start:**

1. Double-click `VRAM-CleanStar.bat` (runs PowerShell with `-ExecutionPolicy Bypass` only for this script).
2. Alternatively in a console:
   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Path\to\VRAM-CleanStar.ps1"
   ```
   The batch file passes all parameters through, e.g. `VRAM-CleanStar.bat -Analyze`.

Note: If the `.ps1` is started directly via right-click "Run with PowerShell", the Windows ExecutionPolicy may block the script. In that case use the `.bat`.

### WinForms Version (Lite+)

- **Windows 10 or Windows 11** (.NET Framework 4.8 is included by default).
- **No installation** – portable `VRAMCleanStarLite.exe` from `bin\Release`.
- **Administrator rights recommended** for full process visibility (paths, VRAM of all processes).
- **Build** (optional):
  ```cmd
  C:\Windows\Microsoft.NET\Framework\v4.0.30319\MSBuild.exe VRAMCleanStarLite.vbproj /p:Configuration=Release
  ```
  or with .NET SDK:
  ```cmd
  dotnet build VRAMCleanStarLite.vbproj -c Release
  ```
- **Start:** Double-click `bin\Release\VRAMCleanStarLite.exe`.

**Usage:**
1. Set **Min. VRAM (MB)** (Default 50 MB) – processes below are hidden.
2. Click **SCAN** – GPU adapters are detected, processes with VRAM ≥ threshold are listed.
3. **Upper list** (Closable Processes): Check boxes for targeted termination.
4. **Lower list** (Protected Processes): Display only with reason (Windows/Driver/Security/Game/Own Process).
5. **Buttons**: `AUSGEWÄHLTE` (only selected) or `ALLES SCHLIESSEN` (all closable) – with confirmation dialog.
6. After closing: Automatic rescan, status shows freed VRAM.

---

## 3. Security Concept

System stability takes precedence over a few megabytes of VRAM.

- **Integrated protection list plus patterns:** Windows core processes, services, security processes (Defender), Desktop Window Manager, Explorer, audio/input services, graphics driver and vendor processes (AMD, NVIDIA, Intel), Xbox Game Bar, WebView2, own process and its parent chain are always protected.
- **Unknown processes are protected by default.** Only apps from the built-in catalog or explicitly released by the user (`AllowedApps`, Menu [12]) are candidates.
- **Games are never terminated.** Detected via names, `-Win64-Shipping`/`-Win32-Shipping` patterns, game directories (Steam, Epic, GOG, Ubisoft, EA, Xbox, Riot, Battle.net, Rockstar, itch, `\Games\`, …) and as a precaution for fullscreen windows with high dedicated VRAM usage.
- **Other Windows sessions**, processes under `%SystemRoot%`, `\WindowsApps\` or `\SystemApps\`, and processes without readable path are not touched.
- **Before every action, a fresh check is performed:** Process ID, process name, start time, and session must exactly match the analysis. Additionally, the protection classification is re-evaluated (including game detection). If a check fails, the process is skipped and logged.
- **Two-stage closing:** First regular via `CloseMainWindow()` (process can save/prompt), then wait time (`GracefulTimeoutSec`). Only for remaining processes can forced termination be used after explicit confirmation (`Stop-Process -Id -Force`). With `RequireDoubleConfirmForForce = true`, a second warning is required.
- **No `taskkill /F /T`, no process tree kill, no termination of services or drivers.** No registry values, page files, security functions, or system services are modified.
- **No browser tabs or individual child processes are targeted.** A user-selected browser group is closed regularly via the window; remaining background processes are only forced after separate confirmation.
- **Protection wins:** If a name is simultaneously in `AllowedApps` and `ProtectedApps` or an integrated protection rule applies, the process remains protected.
- **Configuration storage is atomic** (temp file + Replace/Move) and UTF-8 without BOM.

---

## 4. Measurement: What Is Captured

**Sources:**

1. **Primary: WMI Performance Classes** `Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory`, `..._GPUAdapterMemory`, `..._GPUEngine`.
2. **Fallback: `Get-Counter`** on `\GPU Process Memory(*)\Dedicated Usage|Shared Usage`, `\GPU Adapter Memory(*)\Dedicated Usage|Shared Usage`, `\GPU Engine(*)\Utilization Percentage`.
3. **Adapter Total Data: DXGI** (`CreateDXGIFactory1`/`EnumAdapters1`) with LUID, vendor/device ID, usable dedicated VRAM (`DedicatedVideoMemory`), Shared Limit, and software flag. Fallback: CIM (`Win32_VideoController`) + Registry (`qwMemorySize`).
4. Engine utilization per process and adapter from `GPU Engine` (summation per engine instance, capped at 100% per process).

**Important:**

- **Dedicated** = `DedicatedUsage` (actual local VRAM). **Shared** = `SharedUsage` (spillover to system memory). **LocalUsage** is not misinterpreted as dedicated.
- **Multiple Instances/GPUs:** Process data is deduplicated per `PID + LUID + phys` and then summed per PID. Adapter data is deduplicated per `LUID + phys`. This prevents double counting even if a process runs on multiple GPUs or with multiple contexts.
- Adapter totals use hardware adapters (software adapters like "Microsoft Basic Render Driver" are shown separately and not included in the sum).
- **Reserved Overhead:** `Adapter used − Sum of process dedicated values` shows driver/kernel/session reservations. Windows and graphics drivers reserve dynamically; the sum may therefore differ from the process sum.
- If performance counters are missing or GPU counters are disabled, a clear error message appears; the application does not crash. DXGI adapter data remains usable.
- The LUID changes per session/reboot. Adapters are mapped in the program via LUID.

**Before/After:** Every cleanup creates a before-snapshot, measures again after closing (`MeasurementSettleMs` wait time), and calculates:

- Dedicated total/used/free and Shared used before/after.
- Change in MB and percent (relative to used dedicated memory).
- Estimated release (sum of VRAM values of closed processes from before-snapshot) and **actually measured** release (difference of adapter totals).
- Breakdown per adapter and list of closed processes with method (`Regular` / `Forced`).
- The last comparison is saved under `logs\vram-cleanstar_last-comparison.json` and accessible via Menu [14].

**Measurement Limits:** Actual release may be lower than estimated because the driver buffers memory or other processes simultaneously allocate VRAM. No guaranteed release is ever promised.

---

## 5. Operation – Main Menu

| Selection | Function |
|---|---|
| `[1]` | Full GPU/VRAM Analysis: Adapter table, sums, processes from `MinReportMB`, running games, released apps, HAGS status. |
| `[2]` | Top VRAM Consumers (count `TopCount`), incl. dedicated/Shared/GPU utilization and status. |
| `[3]` | Safe VRAM Cleanup with **Safe** profile (only clearly harmless apps). |
| `[4]` | Gaming Mode with **Gaming** profile (close background programs, protect games, launchers only when game running). |
| `[5]` | Browser Cleanup: Browser overview, background processes, hints on hardware acceleration/background operation, close only after confirmation. |
| `[6]` | Analyze background programs (released apps except browsers), optionally cleanup. |
| `[7]` | Detect overlays and recording programs (incl. protected components like Xbox Game Bar, NVIDIA Overlay, AMD Overlay). |
| `[8]` | GPU Optimization Recommendations (data-driven, no automatic system changes). |
| `[9]` | AMD GPU Diagnostics (adapters, drivers, LUID, usage, top processes per adapter, HAGS, TDR events, optional tools). |
| `[10]` | NVIDIA GPU Diagnostics (like [9], additionally optional `nvidia-smi`). |
| `[11]` | Intel GPU Diagnostics (like [9], additionally optional `xpu-smi`). |
| `[12]` | Manage custom process list (`AllowedApps`): add, remove, clear. |
| `[13]` | Manage protected processes (`ProtectedApps`): add, remove, clear, show integrated protection rules. |
| `[14]` | Show last before/after comparison; additionally current GPU status. |
| `[15]` | Settings: Thresholds, timeouts, force options, log directory, edit profiles, switch active profile. |
| `[16]` | Show logs (list log files, last 80 lines). |
| `[0]` | Exit. |

Every action is implemented; there are no empty menu items.

For candidate lists, select e.g. `1,3`, `2-4`, `a`/`all`, or `0`/empty for cancel. Before closing, a summary with confirmation prompt always follows (Default: No).

---

## 6. Profiles

| Profile | Behavior |
|---|---|
| **Gaming** | Threshold 120 MB, Action `Close`, all categories incl. custom apps. Launchers only suggested when a game is detected. Games are never terminated. |
| **MaxVRAM** | Threshold 80 MB, Action `Suggest`, all categories; Launchers even without game. Suggest instead of auto-close: program asks whether to select interactively. |
| **Safe** | Threshold 250 MB, Action `Close`, only apps with safe profile (Media, Widgets, custom apps only if marked safe – Default: custom apps not automatically included). |
| **Custom** | Threshold 150 MB, Action `Suggest`; all fields editable via Menu [15] (Description, Threshold, Action `Analyze`/`Suggest`/`Close`, Categories, Launcher Rule, "only safe apps"). |

Actions: `Analyze` = display only; `Suggest` = propose, prompt before each action; `Close` = selection and regular close after confirmation.

---

## 7. Command Line (CLI)

```text
VRAM-CleanStar.bat [-Analyze] [-Cleanup] [-Profile Gaming|MaxVRAM|Safe|Custom]
                   [-MinMB <MB>] [-ConfigPath <File>]
```

- `-Analyze`: runs full analysis and exits (Exit code 0; 2 if no GPU data available).
- `-Cleanup`: runs cleanup workflow with active profile (or set via `-Profile`). Interactive selection/confirmation remains active.
- `-Analyze -Cleanup` are combinable.
- `-Profile`: overrides active profile for this session (not persisted).
- `-MinMB`: overrides candidate threshold for this session (not persisted).
- `-ConfigPath`: uses a different configuration file.
- Exit codes: 0 = OK, 1 = critical error, 2 = GPU data unavailable, 3 = Modules missing or could not be loaded.

---

## 8. Configuration (`VRAM-CleanStar.config.json`)

Missing or invalid values are validated against defaults and merged on load; warnings appear in console. Lists are normalized (lowercase, without `.exe`/path, without duplicates).

**Settings:**

| Key | Default | Meaning |
|---|---|---|
| `MinReportMB` | 50 | Display threshold for processes in analysis. |
| `MinCandidateMB` | 150 | Global threshold (profile value takes precedence unless overridden by `-MinMB`). |
| `TopCount` | 20 | Number of top consumers in Menu [2]. |
| `GracefulTimeoutSec` | 8 | Wait time after `CloseMainWindow()` before re-measurement/Force prompt. |
| `MeasurementSettleMs` | 1500 | Wait time before after-snapshot. |
| `AllowForceAfterConfirm` | true | Allow forced termination after confirmation. |
| `RequireDoubleConfirmForForce` | true | Second safety prompt before Force. |
| `ShowWindowTitles` | true | Show window titles in lists. |
| `LogDirectory` | `logs` | Relative to program folder or absolute path. |

**Profiles:** `Gaming`, `MaxVRAM`, `Safe`, `Custom` with `Description`, `MinCandidateMB`, `ActionMode` (`Analyze`/`Suggest`/`Close`), `IncludeCategories`, `RequireGameForLaunchers`, `OnlySafeProfileApps`.

**Lists:**

- `AllowedApps`: explicitly released process names. Only enter what you really may close. Unknown apps only become candidates through this.
- `ProtectedApps`: additional protected process names (take precedence).
- `GameProcesses`: additional game process names for game detection.
- `ActiveProfile`: Default profile at startup.

**Categories:** `Browser`, `Messenger`, `Launcher`, `Media`, `OverlayCapture`, `RgbMonitoring`, `Widget`, `Utility`, `Benutzerdefiniert`.

---

## 9. Catalog (Excerpt)

The built-in catalog comprises approx. 161 recognized applications and components:

- **Browser:** Chrome, Edge, Firefox, Brave, Opera, Opera GX, Vivaldi, Chromium, Yandex, Waterfox, LibreWolf, Floorp, Arc, Zen.
- **Messenger:** Discord (incl. PTB/Canary), Slack, Teams (classic/new), WhatsApp, Telegram, Signal, Skype, Zoom, Webex, Viber, LINE, Element, Mattermost, Guilded, TeamSpeak, Mumble.
- **Launcher:** Steam, Epic Games Launcher, Battle.net, Ubisoft Connect, EA App, Origin, GOG Galaxy, Riot Client, Xbox App, Bethesda.net, Rockstar Games Launcher, itch.io, Playnite, Heroic, Amazon Games.
- **Media:** Spotify, iTunes, Apple Music, VLC, mpv, PotPlayer, foobar2000, AIMP, Winamp, MusicBee, TIDAL, Deezer, Amazon Music, Plex, Kodi, Stremio, MPC-HC/MPC-BE.
- **Overlay/Recording:** OBS Studio, Streamlabs, Medal, Overwolf, Outplayed, ShareX, ScreenToGif, Bandicam, Fraps, XSplit, RivaTuner Statistics Server (RTSS), NVIDIA Broadcast.
- **RGB/Monitoring:** Corsair iCUE, Logitech G HUB, Armoury Crate, ASUS Aura, Razer Synapse, NZXT CAM, HWiNFO, MSI Afterburner, GPU-Z, Open/LibreHardwareMonitor, Core Temp, CPUID HWMonitor, SignalRGB, OpenRGB, FireStorm, TRIXX.
- **Widgets:** Wallpaper Engine, Rainmeter, Lively Wallpaper, TranslucentTB.
- **Protected (Vendor/System) – never candidates:** AMD Radeon Software/AMDRSServ/AMD Overlay/atiesrxx etc., NVIDIA App/Container/NVIDIA Share/Overlay, Intel Graphics Software/Command Center/igfx Services, Xbox Game Bar Components, Microsoft Edge WebView2.
- **Protected (System):** e.g. `System`, `csrss`, `dwm`, `explorer`, `lsass`, `winlogon`, `services`, `svchost`, `SearchHost`, `MsMpEng`, `SecurityHealthService`, `audiodg`, `WUDFHost`, Input/Audio driver processes (Realtek, Nahimic, Synaptics/ELAN) plus patterns for AMD/NVIDIA/Intel/Radeon/igfx/RTK/Nahimic/SynTP.

**Important:** The protection patterns also protect unknown driver processes of these vendors. Unknown applications not in the catalog are not automatically classified as safe.

---

## 10. Vendor Diagnostics ([9]–[11])

- Display matching adapters from DXGI/CIM/Registry: Name, Vendor, Device ID, Driver version/date, PNP ID, LUID, dedicated/Shared limit, Status.
- Current usage from WDDM snapshot and top processes per adapter (by LUID).
- HAGS Status (Hardware Accelerated GPU Scheduling, read-only).
- TDR Events (Windows System Log, Event ID 4101, last 7 days; read-only).
- **Optional Tools** (only used if already installed):
  - NVIDIA: `nvidia-smi --query-gpu=index,name,driver_version,memory.total,memory.used,memory.free,utilization.gpu,temperature.gpu,power.draw --format=csv,noheader,nounits` (Timeout 8 s).
  - Intel: `xpu-smi discovery` (Timeout 8 s).
  - AMD: `amd-smi --version` (if present); otherwise hint to WDDM Counter/ADLX and Radeon Software status.
- If a tool is missing, a clear hint is given – no error, no installation, no download.

---

## 11. Recommendations ([8]) – Hints Only

Recommendations are generated from current data, e.g.:

- VRAM Pressure (free < 10% or < 512 MB = high; < 25% = medium), heavy Shared usage.
- Largest released apps and browsers with high consumption.
- Running games (protected), no longer needed launchers, overlays/recordings, RGB/Monitoring/Widget programs.
- Windows Game Bar/Game DVR: if `AppCaptureEnabled` is active, hint to "Settings → Gaming → Captures" (read-only, nothing changed).
- HAGS Status as information (HAGS can improve latency and have slightly different VRAM reservation; no automatic change).
- Multiple graphics cards: Hint to Windows Graphics Settings per app.
- Driver age > 12 months: Hint to vendor update.
- Honesty note: no RAM/Temp/Cache Cleaner; manual driver reset (`Win+Ctrl+Shift+B`) is not a VRAM cleaner and is not automated.

All recommendations are hints only. The program changes no registry, no services, and no drivers.

---

## 12. Logs

- One file per day: `logs\vram-cleanstar_YYYY-MM-DD.log` (UTF-8 without BOM).
- Entries with timestamp and level `INFO`, `WARN`, `ERROR`, `ACTION`, `DEBUG`.
- Actions (`CloseMainWindow`, regular exit, forced exit, skipped processes) logged with PID, Name, and Reason.
- Menu [16] shows log files and last 80 lines; last comparison as JSON in same folder.
- If configured log directory fails, falls back to `%LOCALAPPDATA%\VRAM-CleanStar\logs` (Module) or `%TEMP%\vram-cleanstar-logs` (Main script).

---

## 13. What VRAM-CleanStar Deliberately Does Not Do

- No "empty RAM", no Temp/Cache cleaning as alleged VRAM release.
- No disabling or terminating services, drivers, or Windows security functions.
- No modification of registry, page file, drivers, or system settings.
- No `taskkill /F /T`, no blanket process tree kills, no threshold auto-kills.
- No termination of games, no automatic browser settings changes (hardware acceleration only recommended).
- No automatic driver/tool installation, no internet access, no telemetry.
- No hidden background actions: every cleanup requires selection and confirmation; Force requires additional confirmation(s).

---

## 14. Troubleshooting

| Symptom | Cause / Solution |
|---|---|
| "GPU performance indicators not available" | GPU counters disabled/no WDDM 2+ drivers or WMI broken. `Get-Counter -ListSet 'GPU Process Memory'` check; DXGI adapter data remains visible. Exit code 2 for `-Analyze`. |
| Process appears as "PROTECTED (Path not readable)" | Process runs elevated; optionally start as Admin or add process to `AllowedApps` (path check remains as protection for unreadable path). |
| Process cannot be closed | No main window (background process) or not responding. Regularly only `CloseMainWindow` used; Force only after confirmation. |
| Configuration ignored | JSON corrupt or wrong values; heed console warning. Defaults are merged, file not overwritten unasked. |
| Batch does not start | Check PowerShell path/folder; scripts must be in same folder as `.bat`. |
| "Module not found" | All three files (`VRAM-CleanStar.ps1`, `.Core.psm1`, `.Catalog.psm1`) must be in same folder. |
| Log directory not writable | Change `LogDirectory` in Menu [15]; Fallback to `%LOCALAPPDATA%` or `%TEMP%`. |

---

## 15. Test Status (Honest)

**Date:** 2026-12-23

**Actually executed on development machine:**

- Windows 10 Pro 19045, 64-Bit, PowerShell 5.1 (no pwsh installed), AMD Radeon RX 6650 XT (Driver 32.0.21045.29003).
- `Tests\Test-VramCleanStar.ps1`: **23 of 23 Tests Passed, 0 Failed, 0 Skipped** (Exit code 0).
  - AST Syntax Check of all `.ps1`/`.psm1`.
  - Unit Tests: Catalog (161 entries), Protection Patterns, Config Merge/Save/Load (Temp), Process Names, Instance Parser, Selection Parser, Protection Classification, Game Detection, Profile Groups, Browser Overview, Comparison Math.
  - Live Tests: DXGI/CIM Adapter, WMI Snapshot, `Get-Counter` Fallback (fresh comparison, Tolerance 128 MB), Process Analysis, Recommendations, TDR Query.
  - Controlled Process Test with copy of `ping.exe`: Protection Checks (wrong start time, wrong name, wrong session, not released → skipped), Regular Close without Window (`NoWindow`/`Remaining`), Force Close only after Release and Re-check.
  - Controlled GUI Test with copy of `mspaint.exe`: `CloseMainWindow` closes test window regularly.
- `-Analyze` via CLI (Start-Process, redirected output): Adapter Source DXGI, Data Source WMI, complete output without errors.
- Menu Smoke Tests with redirected input and **Temporary Configuration**:
  - Previous Round: `[1]`, `[2]`, `[7]`, `[8]`, `[9]`, `[10]`, `[11]`, `[14]`, `[16]`, `[0]`.
  - Current Round: `[5]` (Browser Table, Background Processes, Hints, Candidates, Cancel with `0`), `[6]` (Riot Client as Background Candidate, Cancel), `[12]`/`[13]` (List Menus Opened, Back with `0`), `[14]` (Hint "No Saved Comparison Yet" + Current Status), `[15]` (Settings Menu with All 11 Items Shown, Back with `0`), `[16]` (Log File from Temp Log Directory Listed and Last Lines Read), `[0]`.
  - Found and Fixed Bug: `-ConfigPath` was overwritten by a script initialization; after Fix, Temp Configuration with Log Directory used correctly.

**Not End-to-End Tested / Open:**

- **List Changes and Settings Changes via Menu**: Add/Remove/Clear/Save in `[12]`/`[13]` and Modify/Save in `[15]` not yet played through with inputs. Underlying Save/Load/Validation functions covered by tests.
- **Full Cleanup Menu Flow with Real GPU Consumer**: A test run with `-Cleanup` and temporary config used a `mspaint.exe` copy as released app; Paint generates no GPU Performance Counter lines and thus did not appear as candidate (Abort with "No Candidates Available", No Comparison Saved). The UI Flow Selection → Confirmation → Graceful/Force → After Measurement → Comparison Display is covered by Building Blocks (Close/Comparison Tests) and Code Review, but not with a real GPU-consuming dummy process via Menu.
- **PowerShell 7 (`pwsh`)** – not installed; Code designed for PS 5.1+7 Compatibility, AST Parse only checked with PS 5.1.
- **Windows 11** – not available.
- **NVIDIA and Intel Graphics Cards** and Optional Tools (`nvidia-smi`, `xpu-smi`, `amd-smi`) – not present; Paths implemented but not verified against real Hardware/Tools.
- **Multi-GPU Systems** with Real Mixed Adapters – Dedupe Logic Covered by Unit Test, Not on Real Multi-GPU Hardware.
- **Known Nuance:** `LeagueClientUxRender` classified as Protected Game Component. Thus, when Riot Client/League Client runs, "Running Game Detected" may appear and Gaming Profile Launcher Rule triggers. This is Safe (Over-Protection), Display Could Be Refined.

---

## 16. Disclaimer

VRAM-CleanStar only closes processes that the user explicitly selects and confirms. Unsaved data in closed applications may be lost. The measured VRAM change is a snapshot; Windows and Drivers manage memory dynamically. Use at your own risk, especially with forced termination.
