Imports System
Imports System.Collections.Generic
Imports System.Diagnostics
Imports Microsoft.VisualBasic
Imports System.Globalization
Imports System.Linq
Imports System.Management
Imports System.Text
Imports System.Text.RegularExpressions
Imports System.Threading
Imports System.Threading.Tasks
Imports System.IO

Namespace VRAMCleanStarLite

    Public Class ProcessScanner
        Public Const DefaultMinRamMB As Double = 100.0
        Public Const DefaultMinCpuPercent As Double = 3.0
        Private Const CpuSampleWindowMs As Integer = 250

        Private Shared ReadOnly ProtectedNames As New HashSet(Of String)(StringComparer.OrdinalIgnoreCase) From {
            "system", "idle", "registry", "memory compression", "secure system", "smss", "csrss", "wininit",
            "services", "lsass", "lsaiso", "winlogon", "fontdrvhost", "dwm", "sihost", "taskhostw", "taskhostex",
            "explorer", "startmenuexperiencehost", "shellexperiencehost", "searchhost", "searchapp",
            "searchindexer", "searchprotocolhost", "searchfilterhost", "runtimebroker", "applicationframehost",
            "wmiprvse", "spoolsv", "audiodg", "ctfmon", "conhost", "dllhost", "dashost", "taskmgr", "cmd",
            "powershell", "powershell_ise", "pwsh", "windowsterminal", "openconsole", "userinit", "logonui",
            "consent", "widgets", "widgetservice", "textinputhost", "systemsettings", "lockapp",
            "backgroundtaskhost", "comppkgsrv", "smartscreen", "shellhost", "svchost", "taskhost",
            "securityhealthhost", "securityhealthservice", "securityhealthsystray", "securityhealthui",
            "sechealthui", "msmpeng", "nissrv", "sense", "mssense", "mpdefendercoreservice", "mpcmdrun",
            "mpcopyaccelerator", "sgrmbroker", "wsc_proxy", "trustedinstaller", "tiworker", "mousocoreworker",
            "usoclient", "waasmedicsvc", "waasmedicagent", "wuauclt", "sppextcomobj", "sppsvc", "compattelrunner",
            "devicecensus", "wmiaprv", "winmgmt", "msiexec", "unsecapp", "wudfhost", "wudfcompanionhost",
            "gamebar", "gamebarftserver", "xboxgamebarwidgets", "gamebarpresencewriter",
            "rtkaudioservice64", "rtkauduservice64", "rtkaudiouniversalservice", "nahimicservice",
            "nahimicsvc32", "nahimicsvc64", "nahimic", "amdnoisesuppression", "amdexternaleventsclient",
            "syntpenh", "syntpenhservice", "syntphelper", "etdctrl", "etdservice", "apntex", "apoint", "setpoint",
            "audiosrv", "audioendpointbuilder", "dcomlaunch", "lsm", "synaptics", "ksto", "dax3",
            "dolbyatmos", "dtsapo", "maxxaudio", "smartaudio", "wavesapo", "steamservice"
        }

        Private Shared ReadOnly ProtectedPatterns As New List(Of Regex) From {
            New Regex("^(amd|atie|radeon)", RegexOptions.IgnoreCase),
            New Regex("^nv(container|display|sphelper|telemetry|backend|profileupdater|overlay|share|web helper|app|camera|topps|node|ngx|ofr|fvs|drs)", RegexOptions.IgnoreCase),
            New Regex("^nvidia (share|overlay|app|web helper|geforce overlay|container|telemetry|backend|display)", RegexOptions.IgnoreCase),
            New Regex("^(igfx|intel.*graphics|intel.*audio|intelcphdcpsvc|inteldisplay|intel\(r\) ?graphics)", RegexOptions.IgnoreCase),
            New Regex("^(rtk|realtek|nahimic)", RegexOptions.IgnoreCase),
            New Regex("^(syntp|etd|elan|setpoint|apntex|apoint)", RegexOptions.IgnoreCase),
            New Regex("^(wudf|wdf)", RegexOptions.IgnoreCase),
            New Regex("^(avira|avguard|avcenter|avshadow|avgnt|avg|avast|avp|kav|mcafee|mcshield|norton|nortonsecurity|symantec|eset|ekrn|egui|bitdefender|bdagent|vsserv|malwarebytes|mbam|kaspersky|webroot|wrsa|wrsvc|sophos|trendmicro|crowdstrike|sentinelone|carbonblack|defender|windefend)", RegexOptions.IgnoreCase)
        }

        Private Shared ReadOnly GameNames As New HashSet(Of String)(StringComparer.OrdinalIgnoreCase) From {
            "cs2", "valorant", "valorant-win64-shipping", "cyberpunk2077", "gta5", "gta5_enhanced", "gtav",
            "rdr2", "eldenring", "league of legends", "dota2", "fortniteclient-win64-shipping",
            "fortniteclient-win64-shipping-eac", "escapefromtarkov", "starfield", "baldursgate3", "bg3",
            "bg3_dx11", "helldivers2", "aion2", "civ3conquests", "civ3conquests-unmodded", "overwatch",
            "destiny2", "warframe", "r5apex", "witcher3", "hogwartslegacy", "re4", "residentevil4",
            "monsterhunterworld", "monsterhunterrise", "mhwilds", "fivem", "rustclient", "dayz", "ark",
            "arksa", "arkshooterclient", "rainbowsix", "rainbowsix_dx11", "r6", "siege", "thefinals",
            "thefinals_win64_shipping", "marvelrivals", "marvelrivals-win64-shipping",
            "deltaforceclient-win64-shipping", "oncehuman", "oncehuman-win64-shipping", "spacemarine2",
            "blackmythwukong", "blackmythwukong-win64-shipping", "poe2", "pathofexile", "pathofexile2",
            "pathofexilesteam", "diablo iv", "diabloiv", "worldofwarcraft", "wow", "wowclassic", "d2r",
            "hearthstone", "leagueclient", "leagueclientux", "leagueclientuxrender"
        }

        Private Shared ReadOnly GamePathRules As New List(Of GamePathRule) From {
            New GamePathRule With {.Pattern = "\\steamapps\\common\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\epic games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\gog games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\gog galaxy\\games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\ubisoft game launcher\\games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\ea games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\origin games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\xboxgames\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\riot games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\battle.net\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\amazon games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\rockstar games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\bethesda.net launcher\\games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\itch\\apps\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\itch\\games\\", .RequireMB = 0},
            New GamePathRule With {.Pattern = "\\games\\", .RequireMB = 100}
        }

        Private Shared ReadOnly BrowserNames As New HashSet(Of String)(StringComparer.OrdinalIgnoreCase) From {
            "chrome", "msedge", "msedgewebview2", "firefox", "brave", "opera", "opera_gx", "vivaldi",
            "chromium", "iexplore", "arc", "thorium", "waterfox", "librewolf", "floorp", "zen", "yandex"
        }

        Private Shared ReadOnly BrowserPathPatterns As New List(Of Regex) From {
            New Regex("\\(google\\chrome|microsoft\\edge|mozilla firefox|bravesoftware|opera software|vivaldi|chromium|yandex|librewolf|waterfox)\\", RegexOptions.IgnoreCase)
        }

        Private Shared ReadOnly LauncherNames As New HashSet(Of String)(StringComparer.OrdinalIgnoreCase) From {
            "steam", "steamwebhelper", "steamerrorreporter", "epicgameslauncher", "epicwebhelper",
            "eadesktop", "ealauncher", "origin", "eaapp", "battle.net", "battle.net launcher",
            "riotclientservices", "riotclientux", "riotclientcrashhandler", "galaxyclient", "galaxyclientservice",
            "goggalaxy", "upc", "ubisoftconnect", "ubisoftconnectlauncher", "uplay", "uplaywebcore",
            "rockstargameslauncher", "socialclubhelper", "bethesdalanelauncher", "bethesdanetlauncher",
            "itch", "itchio", "amazongames", "gamelauncher", "xboxapp", "gamingapp", "playnite",
            "heroic", "vortex", "modorganizer", "prismlauncher", "techniclauncher", "curseforge"
        }

        Private Shared ReadOnly LauncherPathPatterns As New List(Of Regex) From {
            New Regex("\\(steam|epic games\\launcher|ea app|origin|battle.net|riot client|gog galaxy|ubisoft game launcher|rockstar games\\launcher|itch|playnite)\\", RegexOptions.IgnoreCase)
        }

        Private Class GamePathRule
            Public Property Pattern As String
            Public Property RequireMB As Integer
        End Class

        Private Shared ReadOnly OwnProcessIds As New HashSet(Of Integer)

        Public Shared Function Scan(minMB As Double) As ScanResult
            Return Scan(minMB, ScanMode.VramOnly)
        End Function

        Public Shared Function Scan(minMB As Double, mode As ScanMode) As ScanResult
            Return Scan(minMB, mode, DefaultMinRamMB, DefaultMinCpuPercent)
        End Function

        Public Shared Function Scan(minMB As Double, mode As ScanMode, minRamMB As Double) As ScanResult
            Return Scan(minMB, mode, minRamMB, DefaultMinCpuPercent)
        End Function

        Public Shared Function Scan(minMB As Double, mode As ScanMode, minRamMB As Double, minCpuPercent As Double) As ScanResult
            Dim result As New ScanResult()
            Dim allProcs As Dictionary(Of Integer, Process) = Nothing

            If minRamMB < 0 Then minRamMB = DefaultMinRamMB
            If minCpuPercent < 0 Then minCpuPercent = DefaultMinCpuPercent

            Try
                ' Initialize own process IDs
                OwnProcessIds.Clear()
                Dim currentPid = Process.GetCurrentProcess().Id
                BuildOwnProcessChain(currentPid)

                ' Get all processes first so CPU sampling can run concurrently with GPU queries
                allProcs = GetAllProcesses()

                ' Start CPU delta sampling in the background; it overlaps GPU/process metadata collection
                Dim cpuTask As Task(Of Dictionary(Of Integer, Double)) = Nothing
                Dim needCpu = (mode <> ScanMode.VramOnly)
                If needCpu Then
                    cpuTask = SampleCpuPercentsAsync(allProcs)
                End If

                ' Get GPU adapters
                result.AdapterNames = GetGpuAdapterNames()

                ' Get GPU process memory via Performance Counters
                Dim gpuMemory = GetGpuProcessMemory()

                Dim cpuSamples As Dictionary(Of Integer, Double) = Nothing
                If cpuTask IsNot Nothing Then
                    Try
                        cpuSamples = cpuTask.GetAwaiter().GetResult()
                    Catch
                        cpuSamples = Nothing
                    End Try
                End If

                For Each kvp In allProcs
                    Dim pid As Integer = kvp.Key
                    Dim p As Process = kvp.Value

                    Dim vramBytes As Long = 0
                    If gpuMemory.ContainsKey(pid) Then vramBytes = gpuMemory(pid)
                    Dim vramMB = Math.Round(vramBytes / 1048576.0, 1)
                    Dim vramQualified = (vramMB > 0 AndAlso vramMB >= minMB)

                    Dim cpuPercent As Double = 0
                    If cpuSamples IsNot Nothing AndAlso cpuSamples.ContainsKey(pid) Then cpuPercent = cpuSamples(pid)
                    Dim cpuQualified = (cpuPercent > 0 AndAlso cpuPercent >= minCpuPercent)

                    Dim isBackgroundMode = (mode = ScanMode.GameBooster OrElse mode = ScanMode.BackgroundOnly OrElse mode = ScanMode.CpuBooster)
                    Dim ramMB As Double = 0
                    If isBackgroundMode Then ramMB = GetWorkingSetMB(p)
                    Dim ramQualified = (ramMB > 0 AndAlso ramMB >= minRamMB)

                    Select Case mode
                        Case ScanMode.VramOnly
                            If Not vramQualified Then Continue For
                        Case ScanMode.GameBooster, ScanMode.CpuBooster
                            ' CPU or VRAM qualifies; RAM stays informational and is not a kill criterion here.
                            If Not vramQualified AndAlso Not cpuQualified Then Continue For
                        Case ScanMode.BackgroundOnly
                            If Not ramQualified Then Continue For
                    End Select

                    If mode = ScanMode.VramOnly Then ramMB = GetWorkingSetMB(p)

                    Dim procName = SafeGetProcessName(p)
                    Dim nameKey = GetProcessNameKey(procName)
                    If String.IsNullOrEmpty(nameKey) Then Continue For

                    Dim procPath = SafeGetProcessPath(p)
                    Dim mainWindow = SafeGetMainWindowTitle(p)
                    Dim isVramProcess = vramQualified
                    Dim protectReason = GetProtectionReason(pid, nameKey, procPath, vramMB)
                    Dim category As String
                    If protectReason IsNot Nothing Then
                        category = "Protected"
                    Else
                        category = ClassifyCategory(nameKey, procPath, isVramProcess)
                    End If

                    Dim pInfo As New ProcessInfo With {
                        .Pid = pid,
                        .Name = procName,
                        .NameKey = nameKey,
                        .Path = procPath,
                        .VRAM_MB = vramMB,
                        .WorkingSet_MB = ramMB,
                        .CpuPercent = cpuPercent,
                        .Category = category,
                        .IsVramProcess = isVramProcess,
                        .MainWindowTitle = mainWindow,
                        .Reason = protectReason
                    }

                    If protectReason IsNot Nothing Then
                        result.ProtectedProcesses.Add(pInfo)
                        result.TotalProtectedVRAM_MB += vramMB
                        result.TotalProtectedRAM_MB += ramMB
                        result.TotalProtectedCpuPercent += cpuPercent
                    Else
                        result.ClosableProcesses.Add(pInfo)
                        result.TotalClosableVRAM_MB += vramMB
                        result.TotalClosableRAM_MB += ramMB
                        result.TotalClosableCpuPercent += cpuPercent
                    End If
                Next

                ' Sort: CPU-first in booster modes, RAM in background-only, VRAM otherwise.
                If mode = ScanMode.CpuBooster OrElse mode = ScanMode.GameBooster Then
                    result.ClosableProcesses = result.ClosableProcesses.OrderByDescending(Function(x) x.CpuPercent).ThenByDescending(Function(x) x.VRAM_MB).ThenByDescending(Function(x) x.WorkingSet_MB).ToList()
                    result.ProtectedProcesses = result.ProtectedProcesses.OrderByDescending(Function(x) x.CpuPercent).ThenByDescending(Function(x) x.VRAM_MB).ThenByDescending(Function(x) x.WorkingSet_MB).ToList()
                ElseIf mode = ScanMode.BackgroundOnly Then
                    result.ClosableProcesses = result.ClosableProcesses.OrderByDescending(Function(x) x.WorkingSet_MB).ThenByDescending(Function(x) x.CpuPercent).ThenByDescending(Function(x) x.VRAM_MB).ToList()
                    result.ProtectedProcesses = result.ProtectedProcesses.OrderByDescending(Function(x) x.WorkingSet_MB).ThenByDescending(Function(x) x.CpuPercent).ThenByDescending(Function(x) x.VRAM_MB).ToList()
                Else
                    result.ClosableProcesses = result.ClosableProcesses.OrderByDescending(Function(x) x.VRAM_MB).ThenByDescending(Function(x) x.CpuPercent).ThenByDescending(Function(x) x.WorkingSet_MB).ToList()
                    result.ProtectedProcesses = result.ProtectedProcesses.OrderByDescending(Function(x) x.VRAM_MB).ThenByDescending(Function(x) x.CpuPercent).ThenByDescending(Function(x) x.WorkingSet_MB).ToList()
                End If

            Catch ex As Exception
                result.ErrorMessage = ex.Message
            Finally
                If allProcs IsNot Nothing Then
                    For Each p In allProcs.Values
                        Try
                            p.Dispose()
                        Catch
                        End Try
                    Next
                End If
            End Try

            Return result
        End Function

        Private Shared Function GetAllProcesses() As Dictionary(Of Integer, Process)
            Dim result As New Dictionary(Of Integer, Process)()
            For Each p As Process In Process.GetProcesses()
                If p.Id > 0 AndAlso Not result.ContainsKey(p.Id) Then
                    result(p.Id) = p
                Else
                    Try
                        p.Dispose()
                    Catch
                    End Try
                End If
            Next
            Return result
        End Function

        Private Shared Async Function SampleCpuPercentsAsync(allProcs As Dictionary(Of Integer, Process)) As Task(Of Dictionary(Of Integer, Double))
            Dim result As New Dictionary(Of Integer, Double)()
            Dim first As New Dictionary(Of Integer, Long)()
            Dim sw = Stopwatch.StartNew()

            ' First pass: buffered TotalProcessorTime snapshot (AccessDenied tolerated per process)
            For Each kvp In allProcs
                Try
                    first(kvp.Key) = kvp.Value.TotalProcessorTime.Ticks
                Catch
                End Try
            Next

            Dim waitMs = Math.Max(1, CpuSampleWindowMs - CInt(sw.ElapsedMilliseconds))
            Await Task.Delay(waitMs).ConfigureAwait(False)
            sw.Stop()

            Dim elapsedMs = Math.Max(1.0, sw.Elapsed.TotalMilliseconds)
            Dim cpuCount = Math.Max(1, Environment.ProcessorCount)

            ' Second pass: delta normalized to total system CPU capacity
            For Each kvp In allProcs
                If Not first.ContainsKey(kvp.Key) Then Continue For
                Try
                    Dim deltaTicks = kvp.Value.TotalProcessorTime.Ticks - first(kvp.Key)
                    Dim pct As Double = 0
                    If deltaTicks > 0 Then
                        pct = (deltaTicks / TimeSpan.TicksPerSecond) * 1000.0 / elapsedMs * 100.0 / cpuCount
                    End If
                    result(kvp.Key) = Math.Round(pct, 1)
                Catch
                End Try
            Next
            Return result
        End Function

        Private Shared Function GetWorkingSetMB(p As Process) As Double
            Try
                Return Math.Round(p.WorkingSet64 / 1048576.0, 1)
            Catch
                Return 0
            End Try
        End Function

        Private Shared Function SafeGetProcessName(p As Process) As String
            Try
                Return p.ProcessName
            Catch
                Return ""
            End Try
        End Function

        Private Shared Function SafeGetProcessPath(p As Process) As String
            Try
                If p.MainModule IsNot Nothing Then Return p.MainModule.FileName
            Catch
            End Try
            Return ""
        End Function

        Private Shared Function SafeGetMainWindowTitle(p As Process) As String
            Try
                Return p.MainWindowTitle
            Catch
                Return ""
            End Try
        End Function

        Private Shared Function SafeHasExited(p As Process) As Boolean
            Try
                Return p.HasExited
            Catch
                Return True
            End Try
        End Function

        Private Shared Function GetProtectionReason(pid As Integer, nameKey As String, path As String, vramMB As Double) As String
            If OwnProcessIds.Contains(pid) Then Return "Eigener Prozess"
            If IsGame(nameKey, path, vramMB) Then Return "Spiel"
            If IsProtected(nameKey, path) Then Return "Windows/Treiber/Sicherheit"
            Return Nothing
        End Function

        Private Shared Function ClassifyCategory(nameKey As String, path As String, isVram As Boolean) As String
            If IsBrowser(nameKey, path) Then Return "Browser"
            If IsLauncher(nameKey, path) Then Return "Launcher"
            If isVram Then Return "VRAM"
            Return "Background"
        End Function

        Private Shared Function IsBrowser(nameKey As String, path As String) As Boolean
            If String.IsNullOrEmpty(nameKey) Then Return False
            If BrowserNames.Contains(nameKey) Then Return True
            If Not String.IsNullOrWhiteSpace(path) Then
                For Each pattern In BrowserPathPatterns
                    If pattern.IsMatch(path) Then Return True
                Next
            End If
            Return False
        End Function

        Private Shared Function IsLauncher(nameKey As String, path As String) As Boolean
            If String.IsNullOrEmpty(nameKey) Then Return False
            If LauncherNames.Contains(nameKey) Then Return True
            If Not String.IsNullOrWhiteSpace(path) Then
                For Each pattern In LauncherPathPatterns
                    If pattern.IsMatch(path) Then Return True
                Next
            End If
            Return False
        End Function

        Private Shared Sub BuildOwnProcessChain(pid As Integer)
            If pid <= 0 OrElse OwnProcessIds.Contains(pid) Then Return
            OwnProcessIds.Add(pid)

            Try
                Dim query = String.Format("SELECT ParentProcessId FROM Win32_Process WHERE ProcessId = {0}", pid)
                Using searcher As New ManagementObjectSearcher(query)
                    For Each obj In searcher.Get()
                        Dim parentId = Convert.ToInt32(obj("ParentProcessId"))
                        If parentId > 0 AndAlso Not OwnProcessIds.Contains(parentId) Then
                            BuildOwnProcessChain(parentId)
                        End If
                    Next
                End Using
            Catch
            End Try
        End Sub

        Private Shared Function GetProcessNameKey(name As String) As String
            If String.IsNullOrWhiteSpace(name) Then Return Nothing
            Dim n = name.Trim().Trim(""""c).Trim()
            If n.Contains("\") OrElse n.Contains("/") Then
                Try
                    n = Path.GetFileName(n)
                Catch
                    Return Nothing
                End Try
            End If
            If n.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) Then
                n = n.Substring(0, n.Length - 4)
            End If
            n = n.Trim().ToLowerInvariant()
            If n.Length < 1 OrElse n.Length > 200 Then Return Nothing
            Dim invalidChars() As Char = {"\"c, "/"c, ":"c, "*"c, "?"c, """"c, "<"c, ">"c, "|"c}
            If n.IndexOfAny(invalidChars) >= 0 Then Return Nothing
            If Regex.IsMatch(n, "^\.+$") Then Return Nothing
            Return n
        End Function

        Private Shared Function IsProtected(nameKey As String, path As String) As Boolean
            If ProtectedNames.Contains(nameKey) Then Return True

            For Each pattern In ProtectedPatterns
                If pattern.IsMatch(nameKey) Then Return True
            Next

            If Not String.IsNullOrWhiteSpace(path) Then
                Try
                    Dim fullPath = System.IO.Path.GetFullPath(path)
                    Dim winDir = Environment.GetFolderPath(Environment.SpecialFolder.Windows)
                    If Not String.IsNullOrEmpty(winDir) Then
                        Dim prefix = winDir.TrimEnd("\"c) & "\"
                        If fullPath.StartsWith(prefix, StringComparison.OrdinalIgnoreCase) Then Return True
                    End If
                    If fullPath.IndexOf("\WindowsApps\", StringComparison.OrdinalIgnoreCase) >= 0 OrElse
                       fullPath.IndexOf("\SystemApps\", StringComparison.OrdinalIgnoreCase) >= 0 Then
                        Return True
                    End If
                Catch
                End Try
            End If

            Return False
        End Function

        Private Shared Function IsGame(nameKey As String, path As String, Optional vramMB As Double = 0) As Boolean
            If GameNames.Contains(nameKey) Then Return True

            If Not String.IsNullOrWhiteSpace(path) Then
                Try
                    Dim fullPath = System.IO.Path.GetFullPath(path)
                    For Each rule In GamePathRules
                        If Regex.IsMatch(fullPath, rule.Pattern, RegexOptions.IgnoreCase) Then
                            If rule.RequireMB = 0 OrElse vramMB >= rule.RequireMB Then Return True
                        End If
                    Next
                Catch
                End Try
            End If

            Return False
        End Function

        Private Shared Function GetGpuAdapterNames() As List(Of String)
            Dim adapters As New List(Of String)
            Try
                Dim searcher As New ManagementObjectSearcher("SELECT Name FROM Win32_VideoController")
                For Each obj In searcher.Get()
                    Dim nameObj = obj("Name")
                    Dim name As String = Nothing
                    If nameObj IsNot Nothing Then name = nameObj.ToString()
                    If Not String.IsNullOrWhiteSpace(name) Then
                        adapters.Add(name)
                    End If
                Next
            Catch
            End Try
            If adapters.Count = 0 Then adapters.Add("GPU 0")
            Return adapters
        End Function

        Private Shared Function GetGpuProcessMemory() As Dictionary(Of Integer, Long)
            Dim result As New Dictionary(Of Integer, Long)()

            Try
                If Not PerformanceCounterCategory.Exists("GPU Process Memory") Then Return result

                Dim category = New PerformanceCounterCategory("GPU Process Memory")
                Dim instanceNames = category.GetInstanceNames()
                For Each instanceName In instanceNames
                    ' Format: pid_1234_luid_0x00000000_0x000128c5_phys_0
                    Dim match = Regex.Match(instanceName, "pid_(\d+)_luid_")
                    If match.Success Then
                        Dim pid = Integer.Parse(match.Groups(1).Value)
                        If pid > 0 Then
                            Try
                                Dim counter = New PerformanceCounter("GPU Process Memory", "Dedicated Usage", instanceName, True)
                                Dim value = CLng(counter.NextValue())
                                If value > 0 Then
                                    If Not result.ContainsKey(pid) Then result(pid) = 0
                                    result(pid) += value
                                End If
                            Catch
                            End Try
                        End If
                    End If
                Next
            Catch
            End Try

            Return result
        End Function

        Public Shared Function CloseProcesses(processes As IEnumerable(Of ProcessInfo)) As CloseResult
            Dim res As New CloseResult()
            Dim list As List(Of ProcessInfo) = If(processes Is Nothing, New List(Of ProcessInfo)(), processes.ToList())

            ' Rebuild own process chain before closing so own process/ancestors are never killed
            OwnProcessIds.Clear()
            BuildOwnProcessChain(Process.GetCurrentProcess().Id)

            ' Write snapshot/log before any process is closed
            res.SnapshotPath = WriteCloseSnapshot(list)

            For Each p In list
                Dim proc As Process = Nothing
                Try
                    proc = Process.GetProcessById(p.Pid)
                    Dim currentName = SafeGetProcessName(proc)
                    Dim nameKey = GetProcessNameKey(currentName)
                    If String.IsNullOrEmpty(nameKey) Then nameKey = p.NameKey
                    Dim currentPath = SafeGetProcessPath(proc)
                    If String.IsNullOrEmpty(currentPath) Then currentPath = p.Path
                    Dim protectReason = GetProtectionReason(p.Pid, nameKey, currentPath, p.VRAM_MB)

                    If protectReason IsNot Nothing Then
                        res.Failed += 1
                        res.Errors.Add(String.Format("{0} (PID {1}) - geschützt: {2}", p.NameKey, p.Pid, protectReason))
                    Else
                        Dim vramBefore = p.VRAM_MB
                        Dim cpuBefore = p.CpuPercent
                        Dim ramBefore = GetWorkingSetMB(proc)
                        If ramBefore <= 0 Then ramBefore = p.WorkingSet_MB

                        Dim hasWindow As Boolean = False
                        Try
                            hasWindow = (proc.MainWindowHandle <> IntPtr.Zero) OrElse Not String.IsNullOrWhiteSpace(proc.MainWindowTitle)
                        Catch
                            hasWindow = Not String.IsNullOrWhiteSpace(p.MainWindowTitle)
                        End Try

                        Dim exited As Boolean = False
                        Dim failure As String = Nothing

                        If hasWindow Then
                            ' Only window processes are asked to close gently. Do not force-kill them here.
                            Try
                                If proc.CloseMainWindow() Then
                                    exited = proc.WaitForExit(2000)
                                End If
                            Catch ex As Exception
                                failure = ex.Message
                            End Try
                            If Not exited AndAlso SafeHasExited(proc) Then exited = True
                            If Not exited AndAlso failure Is Nothing Then
                                failure = "Fenster nicht sanft geschlossen (nicht erzwungen)"
                            End If
                        Else
                            ' Pure background/helper process without a main window.
                            ' Protection and own-process chain were already verified above.
                            Try
                                proc.Kill()
                                exited = proc.WaitForExit(3000)
                            Catch ex As Exception
                                failure = ex.Message
                            End Try
                            If Not exited AndAlso SafeHasExited(proc) Then exited = True
                            If Not exited AndAlso failure Is Nothing Then failure = "Timeout"
                        End If

                        If exited Then
                            res.Closed += 1
                            res.FreedMB += vramBefore
                            res.FreedRamMB += Math.Round(ramBefore, 1)
                            res.FreedCpuApprox += cpuBefore
                        Else
                            res.Failed += 1
                            res.Errors.Add(String.Format("{0} (PID {1}) - {2}", p.NameKey, p.Pid, failure))
                        End If
                    End If
                Catch ex As Exception
                    res.Failed += 1
                    res.Errors.Add(String.Format("{0} (PID {1}) - {2}", p.NameKey, p.Pid, ex.Message))
                Finally
                    If proc IsNot Nothing Then
                        Try
                            proc.Dispose()
                        Catch
                        End Try
                    End If
                End Try
            Next
            Return res
        End Function

        Private Shared Function WriteCloseSnapshot(processes As List(Of ProcessInfo)) As String
            If processes Is Nothing OrElse processes.Count = 0 Then Return ""

            Dim json = BuildSnapshotJson(processes)
            Dim dirs As New List(Of String)()
            Dim localAppData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData)
            If Not String.IsNullOrWhiteSpace(localAppData) Then
                dirs.Add(Path.Combine(localAppData, "VRAMCleanStarLite", "snapshots"))
            End If
            dirs.Add(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "snapshots"))

            For Each candidateDir In dirs
                Try
                    Directory.CreateDirectory(candidateDir)
                    Dim fileName = String.Format(CultureInfo.InvariantCulture, "close-snapshot-{0:yyyyMMdd-HHmmss-fff}.json", DateTime.Now)
                    Dim fullPath = Path.Combine(candidateDir, fileName)
                    File.WriteAllText(fullPath, json, New UTF8Encoding(False))
                    Return fullPath
                Catch
                End Try
            Next
            Return ""
        End Function

        Private Shared Function BuildSnapshotJson(processes As List(Of ProcessInfo)) As String
            Dim sb As New StringBuilder()
            sb.AppendLine("{")
            sb.Append("  ""CreatedAt"": """).Append(JsonEscape(DateTime.Now.ToString("o", CultureInfo.InvariantCulture))).AppendLine(""",")
            sb.AppendLine("  ""Processes"": [")
            Dim first As Boolean = True
            For Each p In processes
                If Not first Then sb.AppendLine(",")
                first = False

                Dim name = p.Name
                If String.IsNullOrEmpty(name) Then name = p.NameKey
                Dim path = p.Path
                Dim startTime = ""
                Try
                    Using proc = Process.GetProcessById(p.Pid)
                        Dim currentName = SafeGetProcessName(proc)
                        If Not String.IsNullOrEmpty(currentName) Then name = currentName
                        Dim currentPath = SafeGetProcessPath(proc)
                        If Not String.IsNullOrEmpty(currentPath) Then path = currentPath
                        Try
                            startTime = proc.StartTime.ToString("o", CultureInfo.InvariantCulture)
                        Catch
                        End Try
                    End Using
                Catch
                End Try

                sb.AppendLine("    {")
                sb.Append("      ""Name"": """).Append(JsonEscape(name)).AppendLine(""",")
                sb.Append("      ""Path"": """).Append(JsonEscape(If(path, ""))).AppendLine(""",")
                sb.Append("      ""PID"": ").Append(p.Pid.ToString(CultureInfo.InvariantCulture)).AppendLine(",")
                sb.Append("      ""StartTime"": """).Append(JsonEscape(startTime)).AppendLine(""",")
                sb.Append("      ""VRAM_MB"": ").Append(p.VRAM_MB.ToString("0.0", CultureInfo.InvariantCulture)).AppendLine(",")
                sb.Append("      ""RAM_MB"": ").Append(p.WorkingSet_MB.ToString("0.0", CultureInfo.InvariantCulture)).AppendLine(",")
                sb.Append("      ""CpuPercent"": ").Append(p.CpuPercent.ToString("0.0", CultureInfo.InvariantCulture)).AppendLine(",")
                sb.Append("      ""Category"": """).Append(JsonEscape(If(p.Category, ""))).AppendLine("""")
                sb.Append("    }")
            Next
            sb.AppendLine()
            sb.AppendLine("  ]")
            sb.AppendLine("}")
            Return sb.ToString()
        End Function

        Private Shared Function JsonEscape(value As String) As String
            If value Is Nothing Then Return ""
            Dim sb As New StringBuilder(value.Length + 8)
            For Each ch In value
                If ch = ChrW(34) Then
                    sb.Append(ChrW(92)).Append(ChrW(34))
                ElseIf ch = ChrW(92) Then
                    sb.Append(ChrW(92)).Append(ChrW(92))
                ElseIf ch = ChrW(8) Then
                    sb.Append(ChrW(92)).Append("b")
                ElseIf ch = ChrW(12) Then
                    sb.Append(ChrW(92)).Append("f")
                ElseIf ch = ChrW(10) Then
                    sb.Append(ChrW(92)).Append("n")
                ElseIf ch = ChrW(13) Then
                    sb.Append(ChrW(92)).Append("r")
                ElseIf ch = ChrW(9) Then
                    sb.Append(ChrW(92)).Append("t")
                ElseIf AscW(ch) < 32 Then
                    sb.Append(ChrW(92)).Append("u").Append(AscW(ch).ToString("x4", CultureInfo.InvariantCulture))
                Else
                    sb.Append(ch)
                End If
            Next
            Return sb.ToString()
        End Function

        Public Class CloseResult
            Public Property Closed As Integer = 0
            Public Property Failed As Integer = 0
            Public Property FreedMB As Double = 0
            Public Property FreedRamMB As Double = 0
            Public Property FreedCpuApprox As Double = 0
            Public Property SnapshotPath As String = ""
            Public Property Errors As New List(Of String)
        End Class

    End Class

End Namespace
