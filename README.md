# VRAM-CleanStar – GPU- & VRAM-Optimizer (Extreme Edition)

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
