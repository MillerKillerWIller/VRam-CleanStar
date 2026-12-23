Imports System
Imports System.Collections.Generic
Imports System.Diagnostics
Imports System.Linq
Imports System.Management
Imports System.Text.RegularExpressions
Imports System.IO

Namespace VRAMCleanStarLite

    Public Class ProcessScanner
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
            "syntpenh", "syntpenhservice", "syntphelper", "etdctrl", "etdservice", "apntex", "apoint", "setpoint"
        }

        Private Shared ReadOnly ProtectedPatterns As New List(Of Regex) From {
            New Regex("^(amd|atie|radeon)", RegexOptions.IgnoreCase),
            New Regex("^nv(container|display|sphelper|telemetry|backend|profileupdater|overlay|share|web helper|app|camera|topps|node|ngx|ofr|fvs|drs)", RegexOptions.IgnoreCase),
            New Regex("^nvidia (share|overlay|app|web helper|geforce overlay|container|telemetry|backend|display)", RegexOptions.IgnoreCase),
            New Regex("^(igfx|intel.*graphics|intel.*audio|intelcphdcpsvc|inteldisplay|intel\(r\) ?graphics)", RegexOptions.IgnoreCase),
            New Regex("^(rtk|realtek|nahimic)", RegexOptions.IgnoreCase),
            New Regex("^(syntp|etd|elan|setpoint|apntex|apoint)", RegexOptions.IgnoreCase),
            New Regex("^(wudf|wdf)", RegexOptions.IgnoreCase)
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

        Private Class GamePathRule
            Public Property Pattern As String
            Public Property RequireMB As Integer
        End Class

        Private Shared ReadOnly OwnProcessIds As New HashSet(Of Integer)

        Public Shared Function Scan(minMB As Double) As ScanResult
            Dim result As New ScanResult()

            Try
                ' Initialize own process IDs
                OwnProcessIds.Clear()
                Dim currentPid = Process.GetCurrentProcess().Id
                BuildOwnProcessChain(currentPid)

                ' Get GPU adapters
                result.AdapterNames = GetGpuAdapterNames()

                ' Get GPU process memory via Performance Counters
                Dim gpuMemory = GetGpuProcessMemory()

                ' Get all processes
                Dim allProcs = Process.GetProcesses().ToDictionary(Function(p) p.Id)

                For Each kvp In gpuMemory
                    Dim pid = kvp.Key
                    Dim bytes = kvp.Value
                    Dim mb = Math.Round(bytes / 1024.0 / 1024.0, 1)

                    If mb < minMB Then Continue For
                    If Not allProcs.ContainsKey(pid) Then Continue For

                    Dim proc = allProcs(pid)
                    Dim nameKey = GetProcessNameKey(proc.ProcessName)
                    If String.IsNullOrEmpty(nameKey) Then Continue For

                    Dim procPath = ""
                    Try
                        If proc.MainModule IsNot Nothing Then procPath = proc.MainModule.FileName
                    Catch
                        procPath = ""
                    End Try

                    Dim mainWindow = proc.MainWindowTitle

                    ' Check protection reasons
                    Dim protectReason As String = Nothing
                    If OwnProcessIds.Contains(pid) Then
                        protectReason = "Eigener Prozess"
                    ElseIf IsGame(nameKey, procPath) Then
                        protectReason = "Spiel"
                    ElseIf IsProtected(nameKey, procPath) Then
                        protectReason = "Windows/Treiber/Sicherheit"
                    End If

                    Dim pInfo As New ProcessInfo With {
                        .Pid = pid,
                        .Name = proc.ProcessName,
                        .NameKey = nameKey,
                        .Path = procPath,
                        .VRAM_MB = mb,
                        .MainWindowTitle = mainWindow,
                        .Reason = protectReason
                    }

                    If protectReason IsNot Nothing Then
                        result.ProtectedProcesses.Add(pInfo)
                        result.TotalProtectedVRAM_MB += mb
                    Else
                        result.ClosableProcesses.Add(pInfo)
                        result.TotalClosableVRAM_MB += mb
                    End If
                Next

                ' Sort by VRAM descending
                result.ClosableProcesses = result.ClosableProcesses.OrderByDescending(Function(p) p.VRAM_MB).ToList()
                result.ProtectedProcesses = result.ProtectedProcesses.OrderByDescending(Function(p) p.VRAM_MB).ToList()

            Catch ex As Exception
                result.ErrorMessage = ex.Message
            End Try

            Return result
        End Function

        Private Shared Sub BuildOwnProcessChain(pid As Integer)
            If pid <= 0 OrElse OwnProcessIds.Contains(pid) Then Return
            OwnProcessIds.Add(pid)

            Try
                Dim query = String.Format("SELECT ParentProcessId FROM Win32_Process WHERE ProcessId = {0}", pid)
                Dim searcher As New ManagementObjectSearcher(query)
                For Each obj In searcher.Get()
                    Dim parentId = Convert.ToInt32(obj("ParentProcessId"))
                    If parentId > 0 AndAlso Not OwnProcessIds.Contains(parentId) Then
                        BuildOwnProcessChain(parentId)
                    End If
                Next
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

        Private Shared Function IsGame(nameKey As String, path As String) As Boolean
            If GameNames.Contains(nameKey) Then Return True

            If Not String.IsNullOrWhiteSpace(path) Then
                Try
                    Dim fullPath = System.IO.Path.GetFullPath(path)
                    For Each rule In GamePathRules
                        If Regex.IsMatch(fullPath, rule.Pattern, RegexOptions.IgnoreCase) Then
                            If rule.RequireMB = 0 Then Return True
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
            For Each p In processes
                Try
                    Dim proc = Process.GetProcessById(p.Pid)
                    Dim vramBefore = p.VRAM_MB
                    proc.CloseMainWindow()
                    System.Threading.Thread.Sleep(500)
                    If Not proc.HasExited Then
                        proc.Kill()
                        proc.WaitForExit(3000)
                    End If
                    If proc.HasExited Then
                        res.Closed += 1
                        res.FreedMB += vramBefore
                    Else
                        res.Failed += 1
                        res.Errors.Add(String.Format("{0} (PID {1}) - Timeout", p.NameKey, p.Pid))
                    End If
                Catch ex As Exception
                    res.Failed += 1
                    res.Errors.Add(String.Format("{0} (PID {1}) - {2}", p.NameKey, p.Pid, ex.Message))
                End Try
            Next
            Return res
        End Function

        Public Class CloseResult
            Public Property Closed As Integer = 0
            Public Property Failed As Integer = 0
            Public Property FreedMB As Double = 0
            Public Property Errors As New List(Of String)
        End Class

    End Class

End Namespace