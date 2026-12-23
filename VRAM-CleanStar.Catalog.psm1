#Requires -Version 5.1
<#
    VRAM-CleanStar - Catalog (statische Daten)
    Enthaelt: App-Katalog, Schutzlisten, Spiel-Erkennungsregeln, Profil-Standards,
              Browser-Hinweise und Kategorie-Bezeichnungen.
    Dieses Modul aendert nichts am System.
#>

Set-StrictMode -Version 2.0

$script:CategoryLabels = @{
    'Browser'           = 'Browser'
    'Messenger'         = 'Messenger'
    'Launcher'          = 'Game-Launcher'
    'Media'             = 'Medien'
    'OverlayCapture'    = 'Overlay/Aufnahme'
    'RgbMonitoring'     = 'RGB/Monitoring'
    'Widget'            = 'Widget/Hintergrund'
    'Utility'           = 'Utility'
    'Benutzerdefiniert' = 'Benutzerdefiniert'
    'VendorProtected'   = 'Hersteller-Software'
    'SystemComponent'   = 'Windows-Komponente'
    'System'            = 'System/Treiber'
    'Game'              = 'Spiel'
    'Unbekannt'         = 'Unbekannt'
}

function Get-CleanStarCategoryLabel {
    param([string]$Category)
    if ($script:CategoryLabels.ContainsKey($Category)) { return $script:CategoryLabels[$Category] }
    return $Category
}

function Get-CleanStarAllCategories {
    return @('Browser','Messenger','Launcher','Media','OverlayCapture','RgbMonitoring','Widget','Utility','Benutzerdefiniert')
}

# -----------------------------------------------------------------------------
# Browser-Hinweise (Einstellungen werden nur empfohlen, nie automatisch geaendert)
# -----------------------------------------------------------------------------
$script:BrowserAdvice = @{
    'chrome'    = @{ Settings = 'chrome://settings/system'; HardwareAcceleration = 'Hardwarebeschleunigung nur bei VRAM-Druck testweise deaktivieren (kostet CPU/Leistung).'; Background = '"Weiter ausfuehren von Hintergrund-Apps beim Schliessen von Google Chrome" pruefen.' }
    'msedge'    = @{ Settings = 'edge://settings/system'; HardwareAcceleration = 'Hardwarebeschleunigung nur bei VRAM-Druck testweise deaktivieren.'; Background = 'Start-Boost und "Weiterhin im Hintergrund ausfuehren" pruefen.' }
    'firefox'   = @{ Settings = 'about:preferences#general (Leistung)'; HardwareAcceleration = 'Hardwarebeschleunigung/Performance-Einstellungen pruefen.'; Background = 'Hintergrundaufgaben und Update-Dienste beachten.' }
    'brave'     = @{ Settings = 'brave://settings/system'; HardwareAcceleration = 'Hardwarebeschleunigung nur bei Bedarf deaktivieren.'; Background = '"Weiter ausfuehren von Hintergrund-Apps" pruefen.' }
    'opera'     = @{ Settings = 'opera://settings (Erweitert -> System)'; HardwareAcceleration = 'Hardwarebeschleunigung nur bei Bedarf deaktivieren.'; Background = '"Im Hintergrund ausfuehren" pruefen.' }
    'opera_gx'  = @{ Settings = 'opera://settings (Erweitert -> System)'; HardwareAcceleration = 'Hardwarebeschleunigung nur bei Bedarf deaktivieren.'; Background = '"Im Hintergrund ausfuehren" pruefen.' }
    'vivaldi'   = @{ Settings = 'vivaldi://settings (Allgemein/Leistung)'; HardwareAcceleration = 'Hardwarebeschleunigung pruefen.'; Background = 'Hintergrundbetrieb pruefen.' }
    'chromium'  = @{ Settings = 'chrome://settings/system'; HardwareAcceleration = 'Hardwarebeschleunigung nur bei Bedarf deaktivieren.'; Background = 'Hintergrund-Apps pruefen.' }
    'yandex'    = @{ Settings = 'Browser-Einstellungen -> System'; HardwareAcceleration = 'Hardwarebeschleunigung pruefen.'; Background = 'Hintergrundbetrieb pruefen.' }
    'waterfox'  = @{ Settings = 'about:preferences#general'; HardwareAcceleration = 'Hardwarebeschleunigung pruefen.'; Background = 'Hintergrundaufgaben pruefen.' }
    'librewolf' = @{ Settings = 'about:preferences#general'; HardwareAcceleration = 'Hardwarebeschleunigung pruefen.'; Background = 'Hintergrundaufgaben pruefen.' }
    'floorp'    = @{ Settings = 'about:preferences#general'; HardwareAcceleration = 'Hardwarebeschleunigung pruefen.'; Background = 'Hintergrundaufgaben pruefen.' }
    'arc'       = @{ Settings = 'Browser-Einstellungen -> Leistung'; HardwareAcceleration = 'Hardwarebeschleunigung pruefen.'; Background = 'Hintergrundbetrieb pruefen.' }
    'zen'       = @{ Settings = 'about:preferences#general'; HardwareAcceleration = 'Hardwarebeschleunigung pruefen.'; Background = 'Hintergrundaufgaben pruefen.' }
}

function Get-CleanStarBrowserAdvice {
    param([string]$NameKey)
    $k = ([string]$NameKey).ToLowerInvariant()
    if ($script:BrowserAdvice.ContainsKey($k)) { return $script:BrowserAdvice[$k] }
    return @{
        Settings = 'Browser-Einstellungen -> System/Leistung'
        HardwareAcceleration = 'Hardwarebeschleunigung optional pruefen.'
        Background = 'Hintergrundbetrieb pruefen.'
    }
}

# -----------------------------------------------------------------------------
# Schutzlisten (Basis; werden mit Konfiguration ProtectedApps ergaenzt)
# -----------------------------------------------------------------------------
$script:BuiltInProtectedNames = @(
    # Windows-Kern / Sitzung / Shell
    'System','Idle','Registry','Memory Compression','Secure System','smss','csrss','wininit',
    'services','lsass','LSAISO','winlogon','fontdrvhost','dwm','sihost','taskhostw','taskhostex',
    'explorer','StartMenuExperienceHost','ShellExperienceHost','SearchHost','SearchApp',
    'SearchIndexer','SearchProtocolHost','SearchFilterHost','RuntimeBroker','ApplicationFrameHost',
    'WmiPrvSE','spoolsv','audiodg','ctfmon','conhost','dllhost','dasHost','Taskmgr','cmd',
    'powershell','powershell_ise','pwsh','WindowsTerminal','OpenConsole','userinit','LogonUI',
    'consent','Widgets','WidgetService','TextInputHost','SystemSettings','LockApp',
    'backgroundTaskHost','CompPkgSrv','smartscreen','ShellHost','svchost','taskhost',
    # Sicherheit / Defender / Wartung
    'SecurityHealthHost','SecurityHealthService','SecurityHealthSystray','SecurityHealthUI',
    'SecHealthUI','MsMpEng','NisSrv','Sense','MsSense','MpDefenderCoreService','MpCmdRun',
    'MpCopyAccelerator','SgrmBroker','wsc_proxy','TrustedInstaller','TiWorker','MoUsoCoreWorker',
    'UsoClient','WaaSMedicSvc','WaasMedicAgent','wuauclt','SppExtComObj','sppsvc','CompatTelRunner',
    'DeviceCensus','WmiApSrv','winmgmt','msiexec','unsecapp','WUDFHost','WUDFCompanionHost',
    # Windows Game Bar
    'GameBar','GameBarFTServer','XboxGameBarWidgets','GameBarPresenceWriter',
    # Audio-/Eingabe-/Geraetetreiber
    'RtkAudioService64','RtkAudUService64','RtkAudioUniversalService','NahimicService',
    'NahimicSvc32','NahimicSvc64','Nahimic','AMDNoiseSuppression','AMDExternalEventsClient',
    'SynTPEnh','SynTPEnhService','SynTPHelper','ETDCtrl','ETDService','ApntEx','Apoint','SetPoint'
)

$script:ProtectedPatterns = @(
    '^(amd|atie|radeon)',
    '^nv(container|display|sphelper|telemetry|backend|profileupdater|overlay|share|web helper|app|camera|topps|node|ngx|ofr|fvs|drs)',
    '^nvidia (share|overlay|app|web helper|geforce overlay|container|telemetry|backend|display)',
    '^(igfx|intel.*graphics|intel.*audio|intelcphdcpsvc|inteldisplay|intel\(r\) ?graphics)',
    '^(rtk|realtek|nahimic)',
    '^(syntp|etd|elan|setpoint|apntex|apoint)',
    '^(wudf|wdf)'
)

# Bekannte Spiele (Prozessnamen, klein geschrieben; werden nie beendet)
$script:BuiltInGameNames = @(
    'cs2','valorant','valorant-win64-shipping','cyberpunk2077','gta5','gta5_enhanced','gtav',
    'rdr2','eldenring','league of legends','dota2','fortniteclient-win64-shipping',
    'fortniteclient-win64-shipping-eac','escapefromtarkov','starfield','baldursgate3','bg3',
    'bg3_dx11','helldivers2','aion2','civ3conquests','civ3conquests-unmodded','overwatch',
    'destiny2','warframe','r5apex','witcher3','hogwartslegacy','re4','residentevil4',
    'monsterhunterworld','monsterhunterrise','mhwilds','fivem','rustclient','dayz','ark',
    'arksa','arkshooterclient','rainbowsix','rainbowsix_dx11','r6','siege','thefinals',
    'thefinals_win64_shipping','marvelrivals','marvelrivals-win64-shipping',
    'deltaforceclient-win64-shipping','oncehuman','oncehuman-win64-shipping','spacemarine2',
    'blackmythwukong','blackmythwukong-win64-shipping','poe2','pathofexile','pathofexile2',
    'pathofexilesteam','diablo iv','diabloiv','worldofwarcraft','wow','wowclassic','d2r',
    'hearthstone','leagueclient','leagueclientux','leagueclientuxrender'
)

# Pfadregeln fuer Spiele; RequireDedicatedMB = Mindest-VRAM fuer breite Regeln
$script:GamePathRules = @(
    @{ Pattern = '\steamapps\common\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\epic games\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\gog games\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\gog galaxy\games\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\ubisoft game launcher\games\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\ea games\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\xboxgames\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\riot games\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\battle.net\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\amazon games\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\rockstar games\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\bethesda.net launcher\games\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\itch\apps\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\itch\games\'; RequireDedicatedMB = 0 },
    @{ Pattern = '\games\'; RequireDedicatedMB = 100 }
)

function Get-CleanStarBuiltInProtectedNames { return $script:BuiltInProtectedNames }
function Get-CleanStarProtectedPatterns { return $script:ProtectedPatterns }
function Get-CleanStarBuiltInGameNames { return $script:BuiltInGameNames }
function Get-CleanStarGamePathRules { return $script:GamePathRules }

# -----------------------------------------------------------------------------
# Integrierter App-Katalog
# Eligible=$false: erkannt, aber immer geschuetzt (Hersteller-/Systemkomponente).
# -----------------------------------------------------------------------------
$script:CatalogEntries = $null
$script:CatalogIndex   = $null

function Get-CleanStarCatalog {
    if ($null -ne $script:CatalogEntries) { return $script:CatalogEntries }

    $list = New-Object System.Collections.ArrayList

    function Add-CatalogGroup {
        param(
            [string]$Category,
            [string]$Risk,
            [bool]$SafeProfile,
            [bool]$Eligible,
            [object[]]$Items
        )
        foreach ($it in $Items) {
            $key = ([string]$it[0]).ToLowerInvariant()
            $note = ''
            if ($it.Count -ge 3) { $note = [string]$it[2] }
            [void]$list.Add(@{
                Key         = $key
                Name        = [string]$it[1]
                Category    = $Category
                Risk        = $Risk
                SafeProfile = $SafeProfile
                Eligible    = $Eligible
                Note        = $note
            })
        }
    }

    # --- Browser (Medium, nicht Safe-Profil) ---
    Add-CatalogGroup -Category 'Browser' -Risk 'Medium' -SafeProfile $false -Eligible $true -Items @(
        @('chrome','Google Chrome','Tabs/Formulare sichern; Hintergrund-Apps koennen nach dem Schliessen weiterlaufen.'),
        @('msedge','Microsoft Edge','Tabs/Formulare sichern; Start-Boost/Hintergrundmodus kann Prozesse offen halten.'),
        @('firefox','Mozilla Firefox','Tabs/Formulare sichern; Hintergrundaufgaben moeglich.'),
        @('brave','Brave','Tabs/Formulare sichern; Hintergrundmodus moeglich.'),
        @('opera','Opera','Tabs/Formulare sichern; Hintergrundbetrieb moeglich.'),
        @('opera_gx','Opera GX','Tabs/Formulare sichern; Hintergrundbetrieb moeglich.'),
        @('vivaldi','Vivaldi','Tabs/Formulare sichern.'),
        @('chromium','Chromium','Tabs/Formulare sichern.'),
        @('yandex','Yandex Browser','Tabs/Formulare sichern.'),
        @('waterfox','Waterfox','Tabs/Formulare sichern.'),
        @('librewolf','LibreWolf','Tabs/Formulare sichern.'),
        @('floorp','Floorp','Tabs/Formulare sichern.'),
        @('arc','Arc','Tabs/Formulare sichern.'),
        @('zen','Zen Browser','Tabs/Formulare sichern.')
    )

    # --- Messenger (Medium) ---
    Add-CatalogGroup -Category 'Messenger' -Risk 'Medium' -SafeProfile $false -Eligible $true -Items @(
        @('discord','Discord','Laufende Anrufe/Streams und In-Game-Overlay beachten.'),
        @('discordptb','Discord PTB','Laufende Anrufe/Streams beachten.'),
        @('discordcanary','Discord Canary','Laufende Anrufe/Streams beachten.'),
        @('slack','Slack','Ungespeicherte Entwuerfe/Anrufe beachten.'),
        @('teams','Microsoft Teams (klassisch)','Laufende Meetings beachten.'),
        @('ms-teams','Microsoft Teams','Laufende Meetings/Anrufe beachten.'),
        @('whatsapp','WhatsApp','Laufende Anrufe beachten.'),
        @('whatsappdesktop','WhatsApp Desktop','Laufende Anrufe beachten.'),
        @('telegram','Telegram','Laufende Anrufe beachten.'),
        @('signal','Signal','Laufende Anrufe beachten.'),
        @('skype','Skype','Laufende Anrufe beachten.'),
        @('zoom','Zoom','Laufende Meetings beachten.'),
        @('webex','Webex','Laufende Meetings beachten.'),
        @('viber','Viber','Laufende Anrufe beachten.'),
        @('line','LINE','Laufende Anrufe beachten.'),
        @('element','Element','Laufende Anrufe beachten.'),
        @('mattermost','Mattermost','Laufende Anrufe beachten.'),
        @('guilded','Guilded','Laufende Anrufe beachten.'),
        @('ts3client_win64','TeamSpeak 3','Laufende Sprachverbindung wird getrennt.'),
        @('ts3client_win32','TeamSpeak 3 (32 Bit)','Laufende Sprachverbindung wird getrennt.'),
        @('mumble','Mumble','Laufende Sprachverbindung wird getrennt.')
    )

    # --- Game-Launcher (Medium; im Gaming-Profil nur bei erkanntem Spiel) ---
    Add-CatalogGroup -Category 'Launcher' -Risk 'Medium' -SafeProfile $false -Eligible $true -Items @(
        @('steam','Steam','Downloads/Updates koennen unterbrochen werden; bei laufendem Spiel nur schliessen, wenn nicht benoetigt.'),
        @('epicgameslauncher','Epic Games Launcher','Downloads/Updates koennen unterbrochen werden.'),
        @('battle.net','Battle.net','Downloads/Updates koennen unterbrochen werden.'),
        @('ubisoftconnect','Ubisoft Connect','Downloads/Updates koennen unterbrochen werden.'),
        @('upc','Ubisoft Connect (Legacy)','Downloads/Updates koennen unterbrochen werden.'),
        @('eadesktop','EA App','Downloads/Updates koennen unterbrochen werden.'),
        @('origin','EA Origin (Legacy)','Downloads/Updates koennen unterbrochen werden.'),
        @('goggalaxy','GOG Galaxy','Downloads/Updates koennen unterbrochen werden.'),
        @('galaxyclient','GOG Galaxy Client','Downloads/Updates koennen unterbrochen werden.'),
        @('riotclientservices','Riot Client','Downloads/Updates koennen unterbrochen werden.'),
        @('riot client','Riot Client','Downloads/Updates koennen unterbrochen werden.'),
        @('xboxpcapp','Xbox App','Downloads koennen unterbrochen werden.'),
        @('gamingapp','Xbox Gaming App','Downloads koennen unterbrochen werden.'),
        @('bethesdanetlauncher','Bethesda.net Launcher','Downloads/Updates koennen unterbrochen werden.'),
        @('rockstargameslauncher','Rockstar Games Launcher','Downloads/Updates koennen unterbrochen werden.'),
        @('itch','itch.io','Downloads/Updates koennen unterbrochen werden.'),
        @('playnite','Playnite','Launcher-Verwaltung wird beendet.'),
        @('heroic','Heroic Games Launcher','Downloads/Updates koennen unterbrochen werden.'),
        @('amazongames','Amazon Games','Downloads/Updates koennen unterbrochen werden.')
    )

    # --- Medien (Low, Safe-Profil) ---
    Add-CatalogGroup -Category 'Media' -Risk 'Low' -SafeProfile $true -Eligible $true -Items @(
        @('spotify','Spotify','Wiedergabe wird beendet.'),
        @('itunes','iTunes','Wiedergabe wird beendet.'),
        @('applemusic','Apple Music','Wiedergabe wird beendet.'),
        @('vlc','VLC media player','Laufende Wiedergabe wird beendet.'),
        @('mpv','mpv','Laufende Wiedergabe wird beendet.'),
        @('mpvnet','mpv.net','Laufende Wiedergabe wird beendet.'),
        @('potplayermini64','PotPlayer (64 Bit)','Laufende Wiedergabe wird beendet.'),
        @('potplayermini','PotPlayer (32 Bit)','Laufende Wiedergabe wird beendet.'),
        @('foobar2000','foobar2000','Wiedergabe wird beendet.'),
        @('aimp','AIMP','Wiedergabe wird beendet.'),
        @('winamp','Winamp','Wiedergabe wird beendet.'),
        @('musicbee','MusicBee','Wiedergabe wird beendet.'),
        @('tidal','TIDAL','Wiedergabe wird beendet.'),
        @('deezer','Deezer','Wiedergabe wird beendet.'),
        @('amazon music','Amazon Music','Wiedergabe wird beendet.'),
        @('plex','Plex','Wiedergabe wird beendet.'),
        @('plexamp','Plexamp','Wiedergabe wird beendet.'),
        @('plexmediaplayer','Plex Media Player','Wiedergabe wird beendet.'),
        @('kodi','Kodi','Wiedergabe wird beendet.'),
        @('stremio','Stremio','Wiedergabe wird beendet.'),
        @('mpc-hc64','MPC-HC (64 Bit)','Laufende Wiedergabe wird beendet.'),
        @('mpc-be64','MPC-BE (64 Bit)','Laufende Wiedergabe wird beendet.')
    )

    # --- Overlay / Aufnahme (Medium) ---
    Add-CatalogGroup -Category 'OverlayCapture' -Risk 'Medium' -SafeProfile $false -Eligible $true -Items @(
        @('obs64','OBS Studio (64 Bit)','Laufende Aufnahme/Stream wird sofort beendet - vorher pruefen.'),
        @('obs32','OBS Studio (32 Bit)','Laufende Aufnahme/Stream wird sofort beendet - vorher pruefen.'),
        @('obs','OBS Studio','Laufende Aufnahme/Stream wird sofort beendet - vorher pruefen.'),
        @('streamlabs obs','Streamlabs Desktop','Laufende Aufnahme/Stream wird sofort beendet - vorher pruefen.'),
        @('streamlabs','Streamlabs Desktop','Laufende Aufnahme/Stream wird sofort beendet - vorher pruefen.'),
        @('medal','Medal','Clip-Aufnahme/Overlay; laufende Aufnahme beachten.'),
        @('medalencoder','Medal Encoder','Encoder-Prozess der Medal-Aufnahme.'),
        @('overwolf','Overwolf','Overlay-Plattform; kann Spiel-Overlays bereitstellen.'),
        @('outplayed','Outplayed','Spiel-Aufnahme/Highlights beachten.'),
        @('sharex','ShareX','Aufnahme/Overlay; laufende Aufnahme beachten.'),
        @('screentogif','ScreenToGif','Laufende Aufnahme beachten.'),
        @('bandicam','Bandicam','Laufende Aufnahme beachten.'),
        @('fraps','Fraps','Laufende Aufnahme beachten.'),
        @('xsplit.core','XSplit Core','Laufende Aufnahme/Stream beachten.'),
        @('xsplitbroadcaster','XSplit Broadcaster','Laufende Aufnahme/Stream beachten.'),
        @('rivaturerstatisticsserver','RivaTuner Statistics Server (RTSS)','Overlay/Framelimiter; kann in Spielen aktiv sein.'),
        @('nvidia broadcast','NVIDIA Broadcast','KI-Effekte fuer Kamera/Mikrofon - kann GPU stark belasten.')
    )

    # --- RGB / Hardware-Monitoring (Medium) ---
    Add-CatalogGroup -Category 'RgbMonitoring' -Risk 'Medium' -SafeProfile $false -Eligible $true -Items @(
        @('icue','Corsair iCUE','Kann Luefter-/Kuehlungssteuerung betreffen - vor dem Schliessen pruefen.'),
        @('lghub','Logitech G HUB','RGB-/Geraetesteuerung; Profile/Beleuchtung werden beendet.'),
        @('lghub_agent','Logitech G HUB Agent','Hintergrund-Agent von Logitech G HUB.'),
        @('armourycrate','Armoury Crate','Kann Luefter-/Geraetesteuerung betreffen - vor dem Schliessen pruefen.'),
        @('armourycrate.usersessionhelper','Armoury Crate Helper','Kann Luefter-/Geraetesteuerung betreffen.'),
        @('aura','ASUS Aura','RGB-Steuerung.'),
        @('rzsynapse','Razer Synapse','Geraete-/RGB-Steuerung.'),
        @('razer synapse','Razer Synapse','Geraete-/RGB-Steuerung.'),
        @('nzxt cam','NZXT CAM','Kann Luefter-/Pumpensteuerung betreffen - vor dem Schliessen pruefen.'),
        @('hwinfo64','HWiNFO64','Hardware-Monitoring; Sensoren werden nicht mehr aktualisiert.'),
        @('hwinfo32','HWiNFO32','Hardware-Monitoring; Sensoren werden nicht mehr aktualisiert.'),
        @('msiafterburner','MSI Afterburner','Kann Luefterkurve/Uebertaktung betreffen; OSD beachten.'),
        @('gpu-z','GPU-Z','Hardware-Monitoring.'),
        @('openhardwaremonitor','Open Hardware Monitor','Hardware-Monitoring.'),
        @('librehardwaremonitor','LibreHardwareMonitor','Hardware-Monitoring.'),
        @('coretemp','Core Temp','Hardware-Monitoring.'),
        @('hwmonitor','CPUID HWMonitor','Hardware-Monitoring.'),
        @('signalrgb','SignalRGB','RGB-Steuerung.'),
        @('openrgb','OpenRGB','RGB-Steuerung.'),
        @('firestorm','Zotac FireStorm','Kann Lueftersteuerung betreffen.'),
        @('trixx','Sapphire TRIXX','Kann Lueftersteuerung betreffen.')
    )

    # --- Widgets / animierte Hintergruende (Low, Safe-Profil) ---
    Add-CatalogGroup -Category 'Widget' -Risk 'Low' -SafeProfile $true -Eligible $true -Items @(
        @('wallpaper64','Wallpaper Engine','Animierte Desktophintergruende belegen dauerhaft GPU-Speicher.'),
        @('wallpaper32','Wallpaper Engine (32 Bit)','Animierte Desktophintergruende belegen dauerhaft GPU-Speicher.'),
        @('rainmeter','Rainmeter','Desktop-Widgets werden beendet.'),
        @('lively','Lively Wallpaper','Animierte Desktophintergruende werden beendet.'),
        @('livelywallpaper','Lively Wallpaper','Animierte Desktophintergruende werden beendet.'),
        @('translucenttb','TranslucentTB','Taskleisten-Anpassung wird beendet.')
    )

    # --- Sicherheits-/Entwickler-Tools (Low, Safe-Profil) ---
    Add-CatalogGroup -Category 'Utility' -Risk 'Low' -SafeProfile $true -Eligible $true -Items @(
        @('avirabrowser','Avira Browser','Avira Browser-Schutz-Komponente; kann geschlossen werden.'),
        @('opencode','OpenCode','OpenCode CLI Agent; kann geschlossen werden.'),
        ,@('msedgewebview2','Microsoft Edge WebView2','WebView2-Prozesse; werden von Apps bei Bedarf neu gestartet.')
    )

    # --- Hersteller-/Treiberkomponenten (immer geschuetzt) ---
    Add-CatalogGroup -Category 'VendorProtected' -Risk 'Critical' -SafeProfile $false -Eligible $false -Items @(
        @('radeonsoftware','AMD Radeon Software','AMD-Treiber-/Steuerungssoftware - geschuetzt.'),
        @('radeonsoftwarestartup','AMD Radeon Software Startup','AMD-Treiberkomponente - geschuetzt.'),
        @('amdrsserv','AMD Radeon Software Service','AMD-Treiberkomponente - geschuetzt.'),
        @('amdrssrcext','AMD Radeon Software Extension','AMD-Treiberkomponente - geschuetzt.'),
        @('amdrsservice','AMD Radeon Software Service','AMD-Treiberkomponente - geschuetzt.'),
        @('atiesrxx','AMD External Events Service','AMD-Treiberkomponente - geschuetzt.'),
        @('atieclxx','AMD External Events Client','AMD-Treiberkomponente - geschuetzt.'),
        @('amdfendrsr','AMD Crash Defender','AMD-Treiberkomponente - geschuetzt.'),
        @('amdexternaleventsclient','AMD External Events Client','AMD-Treiberkomponente - geschuetzt.'),
        @('amdnoisesuppression','AMD Noise Suppression','AMD-Treiberkomponente - geschuetzt.'),
        @('amdsoftware','AMD Software','AMD-Steuerungssoftware - geschuetzt.'),
        @('cncmd','AMD cncmd','AMD-Treiberkomponente - geschuetzt.'),
        @('nvcontainer','NVIDIA Container','NVIDIA-Treiberkomponente - geschuetzt.'),
        @('nvdisplay.container','NVIDIA Display Container','NVIDIA-Treiberkomponente - geschuetzt.'),
        @('nvsphelper64','NVIDIA Helper','NVIDIA-Treiberkomponente - geschuetzt.'),
        @('nvtelemetrycontainer','NVIDIA Telemetry Container','NVIDIA-Treiberkomponente - geschuetzt.'),
        @('nvidia app','NVIDIA App','NVIDIA-Steuerungssoftware - geschuetzt.'),
        @('nvidia web helper','NVIDIA Web Helper','NVIDIA-Treiberkomponente - geschuetzt.'),
        @('nvbackend','NVIDIA Backend','NVIDIA-Treiberkomponente - geschuetzt.'),
        @('nvprofileupdater64','NVIDIA Profile Updater','NVIDIA-Treiberkomponente - geschuetzt.'),
        @('nvcamera','NVIDIA Camera','NVIDIA-Treiberkomponente - geschuetzt.'),
        @('nvtopps','NVIDIA Topps','NVIDIA-Treiberkomponente - geschuetzt.'),
        @('nvidia container','NVIDIA Container','NVIDIA-Treiberkomponente - geschuetzt.'),
        @('igfxcuiservice','Intel Graphics Command Center Service','Intel-Treiberkomponente - geschuetzt.'),
        @('igfxem','Intel Graphics Event Manager','Intel-Treiberkomponente - geschuetzt.'),
        @('igfxtray','Intel Graphics Tray','Intel-Treiberkomponente - geschuetzt.'),
        @('igfxsrvc','Intel Graphics Service','Intel-Treiberkomponente - geschuetzt.'),
        @('intelgraphicssoftware','Intel Graphics Software','Intel-Steuerungssoftware - geschuetzt.'),
        @('intelgraphicscommandcenter','Intel Graphics Command Center','Intel-Steuerungssoftware - geschuetzt.'),
        @('intelaudioservice','Intel Audio Service','Intel-Audiotreiber - geschuetzt.'),
        @('intelcphdcpsvc','Intel Content Protection HDCP Service','Intel-Treiberkomponente - geschuetzt.'),
        @('inteldisplayaudio','Intel Display Audio','Intel-Audiotreiber - geschuetzt.')
    )

    # --- Windows-Komponenten mit Overlay-Bezug (geschuetzt) ---
    Add-CatalogGroup -Category 'OverlayCapture' -Risk 'Critical' -SafeProfile $false -Eligible $false -Items @(
        @('gamebar','Xbox Game Bar','Windows-Xbox-Game-Bar-Komponente - nur ueber Windows-Einstellungen (Gaming -> Captures) deaktivierbar.'),
        @('gamebarftserver','Xbox Game Bar (FT Server)','Windows-Xbox-Game-Bar-Komponente - geschuetzt.'),
        @('xboxgamebarwidgets','Xbox Game Bar Widgets','Windows-Xbox-Game-Bar-Komponente - geschuetzt.'),
        @('gamebarpresencewriter','Xbox Game Bar Presence Writer','Windows-Xbox-Game-Bar-Komponente - geschuetzt.'),
        @('nvidia share','NVIDIA Share (ShadowPlay)','NVIDIA-Overlay/Aufnahme - Treiberkomponente; ueber NVIDIA App deaktivierbar.'),
        @('nvidia overlay','NVIDIA Overlay','NVIDIA-Overlay - Treiberkomponente; ueber NVIDIA App deaktivierbar.'),
        @('nvidia geforce overlay','NVIDIA GeForce Overlay','NVIDIA-Overlay - Treiberkomponente; ueber NVIDIA App deaktivierbar.'),
        @('amdow','AMD Overlay','AMD-Overlay - Treiberkomponente; ueber AMD-Software deaktivierbar.')
    )



    $script:CatalogEntries = $list.ToArray()
    return $script:CatalogEntries
}

function Get-CleanStarCatalogIndex {
    if ($null -ne $script:CatalogIndex) { return $script:CatalogIndex }
    $idx = @{}
    foreach ($e in (Get-CleanStarCatalog)) {
        if (-not $idx.ContainsKey($e.Key)) { $idx[$e.Key] = $e }
    }
    $script:CatalogIndex = $idx
    return $script:CatalogIndex
}

function Get-CleanStarDefaultConfig {
    return @{
        SchemaVersion = 2
        ActiveProfile = 'Gaming'
        Settings = @{
            MinReportMB               = 50
            MinCandidateMB            = 150
            TopCount                  = 20
            GracefulTimeoutSec        = 8
            MeasurementSettleMs       = 1500
            AllowForceAfterConfirm    = $true
            RequireDoubleConfirmForForce = $true
            ShowWindowTitles          = $true
            LogDirectory              = 'logs'
        }
        Profiles = @{
            Gaming = @{
                Description            = 'Gaming: moeglichst viele sichere Hintergrundprogramme vor dem Spielen schliessen; Launcher nur bei erkanntem Spiel.'
                MinCandidateMB         = 120
                ActionMode             = 'Close'
                IncludeCategories      = @('Browser','Messenger','Launcher','Media','OverlayCapture','RgbMonitoring','Widget','Utility','Benutzerdefiniert')
                RequireGameForLaunchers = $true
                OnlySafeProfileApps    = $false
            }
            MaxVRAM = @{
                Description            = 'Maximale VRAM-Freigabe: alle erkannten Benutzerprogramme mit relevantem GPU-Speicher vorschlagen.'
                MinCandidateMB         = 80
                ActionMode             = 'Suggest'
                IncludeCategories      = @('Browser','Messenger','Launcher','Media','OverlayCapture','RgbMonitoring','Widget','Utility','Benutzerdefiniert')
                RequireGameForLaunchers = $false
                OnlySafeProfileApps    = $false
            }
            Safe = @{
                Description            = 'Sicher: nur eindeutig unkritische Anwendungen (geringes Risiko).'
                MinCandidateMB         = 250
                ActionMode             = 'Close'
                IncludeCategories      = @('Media','Widget','Utility','Benutzerdefiniert')
                RequireGameForLaunchers = $true
                OnlySafeProfileApps    = $true
            }
            Custom = @{
                Description            = 'Benutzerdefiniert: eigene Schwellwerte, Kategorien und Aktionen.'
                MinCandidateMB         = 150
                ActionMode             = 'Suggest'
                IncludeCategories      = @('Browser','Messenger','Launcher','Media','OverlayCapture','RgbMonitoring','Widget','Utility','Benutzerdefiniert')
                RequireGameForLaunchers = $true
                OnlySafeProfileApps    = $false
            }
        }
        AllowedApps    = @()
        ProtectedApps  = @()
        GameProcesses  = @()
    }
}

Export-ModuleMember -Function @(
    'Get-CleanStarCategoryLabel','Get-CleanStarAllCategories','Get-CleanStarBrowserAdvice',
    'Get-CleanStarBuiltInProtectedNames','Get-CleanStarProtectedPatterns',
    'Get-CleanStarBuiltInGameNames','Get-CleanStarGamePathRules',
    'Get-CleanStarCatalog','Get-CleanStarCatalogIndex','Get-CleanStarDefaultConfig'
)



