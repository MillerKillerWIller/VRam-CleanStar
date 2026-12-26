Imports System
Imports System.Collections.Generic
Imports System.Diagnostics
Imports System.Drawing
Imports System.Drawing.Drawing2D
Imports System.IO
Imports System.Linq
Imports System.Reflection
Imports System.Threading.Tasks
Imports System.Windows.Forms

Namespace VRAMCleanStarLite

    Partial Public Class MainForm
        Inherits Form

        Private _lastScanResult As ScanResult
        Private _maxClosableVram As Double = 0
        Private _maxProtectedVram As Double = 0

        Public Sub New()
            InitializeComponent()
            SetupUI()
            WireEvents()
            ApplyModernTheme()
        End Sub

        Private Sub ApplyModernTheme()
            ' Form-Theme
            UiThemeHelper.ApplyTheme(Me)
            Me.Icon = New Icon("VramClear.ico")
            Me.Text = "VRAM-CleanStar Lite+"

            ' Top-Panel
            UiThemeHelper.StyleHeaderPanel(panelTop)
            UiThemeHelper.StyleLabelPrimary(lblMode)
            UiThemeHelper.StyleComboBox(cboScanMode)
            UiThemeHelper.StyleLabelSecondary(lblAdapters)
            UiThemeHelper.StyleLabelPrimary(lblMinMB)
            UiThemeHelper.StyleNumericUpDown(numMinMB)
            UiThemeHelper.StyleLabelPrimary(lblMinRamMB)
            UiThemeHelper.StyleNumericUpDown(numMinRamMB)
            UiThemeHelper.StyleLabelPrimary(lblMinCpuPercent)
            UiThemeHelper.StyleNumericUpDown(numMinCpuPercent)
            numMinCpuPercent.DecimalPlaces = 1
            numMinCpuPercent.Increment = 0.5D

            ' SCAN Button
            UiThemeHelper.StyleRoundedButton(btnScan,
                UiThemeHelper.ColorAccentScan,
                UiThemeHelper.ColorAccentScanHover,
                UiThemeHelper.ColorAccentScanPressed)

            ' SplitContainer Panels
            UiThemeHelper.StyleCard(splitContainer.Panel1)
            UiThemeHelper.StyleCard(splitContainer.Panel2)
            splitContainer.BackColor = UiThemeHelper.ColorBorder

            ' ListViews
            UiThemeHelper.StyleListView(lvClosable)
            UiThemeHelper.StyleListView(lvProtected)

            ' Section Headers (Labels in TableLayoutPanel)
            StyleSectionHeaderLabel(lblClosableHeader, UiThemeHelper.ColorSectionClosable)
            StyleSectionHeaderLabel(lblProtectedHeader, UiThemeHelper.ColorSectionProtected)

            ' Bottom Panel (TableLayoutPanel)
            tlpBottom.BackColor = UiThemeHelper.ColorBg
            pnlBadges.BackColor = UiThemeHelper.ColorBg
            UiThemeHelper.StyleLabelMuted(lblStatus)

            ' Badge Labels
            StyleBadgeLabel(lblBadgeClosable, UiThemeHelper.ColorAccentScan)
            StyleBadgeLabel(lblBadgeProtected, UiThemeHelper.ColorSectionProtected)

            ' Buttons
            UiThemeHelper.StyleRoundedButton(btnCloseSelected,
                UiThemeHelper.ColorAccentCloseSelected,
                UiThemeHelper.ColorAccentCloseSelectedHover,
                UiThemeHelper.ColorAccentCloseSelectedPressed)

            UiThemeHelper.StyleRoundedButton(btnCloseAll,
                UiThemeHelper.ColorAccentCloseAll,
                UiThemeHelper.ColorAccentCloseAllHover,
                UiThemeHelper.ColorAccentCloseAllPressed)

            ' Draw-Events für ListViews
            AddHandler lvClosable.DrawColumnHeader, AddressOf OnDrawColumnHeader
            AddHandler lvClosable.DrawSubItem, AddressOf OnDrawSubItemClosable
            AddHandler lvProtected.DrawColumnHeader, AddressOf OnDrawColumnHeader
            AddHandler lvProtected.DrawSubItem, AddressOf OnDrawSubItemProtected
        End Sub

        Private Sub StyleSectionHeaderLabel(lbl As Label, indicatorColor As Color)
            lbl.BackColor = UiThemeHelper.ColorCard
            lbl.ForeColor = UiThemeHelper.ColorTextPrimary
            lbl.Font = UiThemeHelper.FontSectionHeader
            lbl.Padding = New Padding(12, 0, 12, 0)
            ' Indicator wird nicht mehr benötigt, da Label im TableLayoutPanel liegt
        End Sub

        Private Sub StyleBadgeLabel(lbl As Label, accentColor As Color)
            lbl.BackColor = UiThemeHelper.ColorCard
            lbl.ForeColor = accentColor
            lbl.Font = New Font(UiThemeHelper.FontFamilyName, 8.5F, FontStyle.Bold, GraphicsUnit.Point)
            lbl.Padding = New Padding(8, 0, 8, 0)
            lbl.Margin = New Padding(0, 0, 6, 0)
            lbl.MinimumSize = New Size(150, 32)
            lbl.AutoSize = True
            lbl.TextAlign = ContentAlignment.MiddleLeft
        End Sub

        Private Sub WireEvents()
            AddHandler btnScan.Click, AddressOf btnScan_Click
            AddHandler lvClosable.ItemChecked, AddressOf lvClosable_ItemChecked
            AddHandler btnCloseSelected.Click, AddressOf btnCloseSelected_Click
            AddHandler btnCloseAll.Click, AddressOf btnCloseAll_Click
        End Sub

        Private Sub SetupUI()
            ' Double buffering für ListViews (via Reflection da Protected)
            GetType(ListView).InvokeMember("DoubleBuffered",
                BindingFlags.NonPublic Or BindingFlags.Instance Or BindingFlags.SetProperty,
                Nothing, lvClosable, New Object() {True})
            GetType(ListView).InvokeMember("DoubleBuffered",
                BindingFlags.NonPublic Or BindingFlags.Instance Or BindingFlags.SetProperty,
                Nothing, lvProtected, New Object() {True})

            ' Standardmodus: Game Booster
            cboScanMode.SelectedIndex = 1
            cboScanMode.DropDownWidth = 300

            ' Spaltenbreiten initial setzen
            ConfigureColumns()
        End Sub

        Private Sub ConfigureColumns()
            ' lvClosable: PID, Name, VRAM, RAM, CPU, Typ/Kategorie, Window
            chClosablePid.Width = 44
            chClosableName.Width = 180
            chClosableVRAM.Width = 90
            chClosableVRAM.TextAlign = HorizontalAlignment.Right
            chClosableRAM.Width = 90
            chClosableRAM.TextAlign = HorizontalAlignment.Right
            chClosableCpu.Width = 75
            chClosableCpu.TextAlign = HorizontalAlignment.Right
            chClosableCategory.Width = 105
            chClosableCategory.TextAlign = HorizontalAlignment.Left
            chClosableWindow.Width = -2 ' Fill

            ' lvProtected: PID, Name, VRAM, RAM, CPU, Typ/Kategorie, Grund, Window
            chProtectedPid.Width = 60
            chProtectedName.Width = 175
            chProtectedVRAM.Width = 85
            chProtectedVRAM.TextAlign = HorizontalAlignment.Right
            chProtectedRAM.Width = 85
            chProtectedRAM.TextAlign = HorizontalAlignment.Right
            chProtectedCpu.Width = 70
            chProtectedCpu.TextAlign = HorizontalAlignment.Right
            chProtectedCategory.Width = 100
            chProtectedCategory.TextAlign = HorizontalAlignment.Left
            chProtectedReason.Width = 160
            chProtectedWindow.Width = -2 ' Fill
        End Sub

        Private Function GetSelectedScanMode() As ScanMode
            Select Case cboScanMode.SelectedIndex
                Case 0
                    Return ScanMode.VramOnly
                Case 1
                    Return ScanMode.CpuBooster
                Case 2
                    Return ScanMode.BackgroundOnly
                Case Else
                    Return ScanMode.CpuBooster
            End Select
        End Function

        Private Sub SetInputsEnabled(enabled As Boolean)
            btnScan.Enabled = enabled
            cboScanMode.Enabled = enabled
            numMinMB.Enabled = enabled
            numMinRamMB.Enabled = enabled
            numMinCpuPercent.Enabled = enabled
        End Sub

        Private Async Sub btnScan_Click(sender As Object, e As EventArgs)
            Dim mode = GetSelectedScanMode()
            Dim minMB = CDbl(numMinMB.Value)
            Dim minRamMB = CDbl(numMinRamMB.Value)
            Dim minCpuPercent = CDbl(numMinCpuPercent.Value)

            SetInputsEnabled(False)
            btnCloseSelected.Enabled = False
            btnCloseAll.Enabled = False
            btnScan.Text = "SCAN..."
            lblStatus.Text = "Scanne Prozesse (" & cboScanMode.Text & ")..."
            lvClosable.Items.Clear()
            lvProtected.Items.Clear()
            _lastScanResult = Nothing
            lblBadgeClosable.Text = "Schließbar: 0 MB VRAM / 0 MB RAM / 0.0% CPU (0)"
            lblBadgeProtected.Text = "Geschützt: 0 MB VRAM / 0 MB RAM / 0.0% CPU (0)"
            lblAdapters.Text = "GPU-Adapter: -"
            UpdateSectionHeaders()

            Try
                _lastScanResult = Await Task.Run(Function() ProcessScanner.Scan(minMB, mode, minRamMB, minCpuPercent))

                If Not String.IsNullOrEmpty(_lastScanResult.ErrorMessage) Then
                    lblStatus.Text = "Fehler: " & _lastScanResult.ErrorMessage
                Else
                    PopulateLists()
                    lblAdapters.Text = String.Format("GPU-Adapter: {0}  |  Modus: {1}  |  Schwellen: VRAM >= {2:F0} MB, CPU >= {3:F1} %, RAM >= {4:F0} MB",
                        String.Join(", ", _lastScanResult.AdapterNames), cboScanMode.Text, minMB, minCpuPercent, minRamMB)
                    lblStatus.Text = String.Format("Fertig: {0} schließbar ({1:F1} MB VRAM / {2:F1} MB RAM / {3:F1}% CPU), {4} geschützt.",
                        _lastScanResult.ClosableProcesses.Count, _lastScanResult.TotalClosableVRAM_MB,
                        _lastScanResult.TotalClosableRAM_MB, _lastScanResult.TotalClosableCpuPercent, _lastScanResult.ProtectedProcesses.Count)
                End If
            Catch ex As Exception
                lblStatus.Text = "Fehler: " & ex.Message
            Finally
                SetInputsEnabled(True)
                btnScan.Text = "SCAN"
                UpdateButtonStates()
            End Try
        End Sub

        Private Sub PopulateLists()
            lvClosable.BeginUpdate()
            lvProtected.BeginUpdate()

            ' Max VRAM für ProgressBars berechnen
            _maxClosableVram = If(_lastScanResult.ClosableProcesses.Count > 0,
                _lastScanResult.ClosableProcesses.Max(Function(p) p.VRAM_MB), 0)
            _maxProtectedVram = If(_lastScanResult.ProtectedProcesses.Count > 0,
                _lastScanResult.ProtectedProcesses.Max(Function(p) p.VRAM_MB), 0)

            UiThemeHelper.SetMaxVramCache("closable", _maxClosableVram)
            UiThemeHelper.SetMaxVramCache("protected", _maxProtectedVram)

            For Each p In _lastScanResult.ClosableProcesses
                Dim item As New ListViewItem(p.Pid.ToString())
                item.SubItems.Add(p.NameKey)
                item.SubItems.Add(p.VRAM_MB.ToString("F1"))
                item.SubItems.Add(p.WorkingSet_MB.ToString("F1"))
                item.SubItems.Add(p.CpuPercent.ToString("F1"))
                item.SubItems.Add(If(String.IsNullOrEmpty(p.Category), "", p.Category))
                item.SubItems.Add(If(String.IsNullOrEmpty(p.MainWindowTitle), "", p.MainWindowTitle))
                item.Tag = p
                lvClosable.Items.Add(item)
            Next

            For Each p In _lastScanResult.ProtectedProcesses
                Dim item As New ListViewItem(p.Pid.ToString())
                item.SubItems.Add(p.NameKey)
                item.SubItems.Add(p.VRAM_MB.ToString("F1"))
                item.SubItems.Add(p.WorkingSet_MB.ToString("F1"))
                item.SubItems.Add(p.CpuPercent.ToString("F1"))
                item.SubItems.Add(If(String.IsNullOrEmpty(p.Category), "", p.Category))
                item.SubItems.Add(If(String.IsNullOrEmpty(p.Reason), "", p.Reason))
                item.SubItems.Add(If(String.IsNullOrEmpty(p.MainWindowTitle), "", p.MainWindowTitle))
                item.Tag = p
                lvProtected.Items.Add(item)
            Next

            lvClosable.EndUpdate()
            lvProtected.EndUpdate()

            ' Spaltenbreiten anpassen
            AutoSizeColumns()

            ' Section Header Counts aktualisieren
            UpdateSectionHeaders()

            lblBadgeClosable.Text = String.Format("Schließbar: {0:F0} MB VRAM / {1:F0} MB RAM / {2:F1}% CPU ({3})",
                _lastScanResult.TotalClosableVRAM_MB, _lastScanResult.TotalClosableRAM_MB, _lastScanResult.TotalClosableCpuPercent, _lastScanResult.ClosableProcesses.Count)
            lblBadgeProtected.Text = String.Format("Geschützt: {0:F0} MB VRAM / {1:F0} MB RAM / {2:F1}% CPU ({3})",
                _lastScanResult.TotalProtectedVRAM_MB, _lastScanResult.TotalProtectedRAM_MB, _lastScanResult.TotalProtectedCpuPercent, _lastScanResult.ProtectedProcesses.Count)
        End Sub

        Private Sub AutoSizeColumns()
            ' lvClosable: PID, Name, VRAM, RAM, CPU, Typ/Kategorie, Window
            lvClosable.AutoResizeColumns(ColumnHeaderAutoResizeStyle.HeaderSize)
            chClosablePid.Width = 44 ' Fixed for checkbox
            chClosableName.Width = 180
            chClosableVRAM.Width = 90
            chClosableRAM.Width = 90
            chClosableCpu.Width = 75
            chClosableCategory.Width = 105
            chClosableWindow.Width = -2 ' Fill remaining space

            ' lvProtected: PID, Name, VRAM, RAM, CPU, Typ/Kategorie, Grund, Window
            lvProtected.AutoResizeColumns(ColumnHeaderAutoResizeStyle.HeaderSize)
            chProtectedPid.Width = 60
            chProtectedName.Width = 175
            chProtectedVRAM.Width = 85
            chProtectedRAM.Width = 85
            chProtectedCpu.Width = 70
            chProtectedCategory.Width = 100
            chProtectedReason.Width = 160
            chProtectedWindow.Width = -2 ' Fill remaining space
        End Sub

        Private Sub UpdateSectionHeaders()
            Dim closableCount = If(_lastScanResult IsNot Nothing AndAlso _lastScanResult.ClosableProcesses IsNot Nothing, _lastScanResult.ClosableProcesses.Count, 0)
            Dim protectedCount = If(_lastScanResult IsNot Nothing AndAlso _lastScanResult.ProtectedProcesses IsNot Nothing, _lastScanResult.ProtectedProcesses.Count, 0)

            lblClosableHeader.Text = String.Format("SCHLIEßBARE PROZESSE  ({0})", closableCount)
            lblProtectedHeader.Text = String.Format("GESCHÜTZTE PROZESSE  ({0})", protectedCount)
        End Sub

        Private Sub UpdateButtonStates()
            Dim hasChecked = lvClosable.CheckedItems.Count > 0
            Dim hasClosable = _lastScanResult IsNot Nothing AndAlso _lastScanResult.ClosableProcesses.Count > 0

            btnCloseSelected.Enabled = hasChecked
            btnCloseAll.Enabled = hasClosable
        End Sub

        Private Sub lvClosable_ItemChecked(sender As Object, e As ItemCheckedEventArgs)
            UpdateButtonStates()
            ' Row repaint für Checkbox-Änderung
            lvClosable.Invalidate(e.Item.Bounds)
        End Sub

        Private Async Sub btnCloseSelected_Click(sender As Object, e As EventArgs)
            Dim checkedItems = lvClosable.CheckedItems.Cast(Of ListViewItem)().Select(Function(i) CType(i.Tag, ProcessInfo)).ToList()
            If checkedItems.Count = 0 Then Return

            Dim totalVram = checkedItems.Sum(Function(p) p.VRAM_MB)
            Dim totalRam = checkedItems.Sum(Function(p) p.WorkingSet_MB)
            Dim totalCpu = checkedItems.Sum(Function(p) p.CpuPercent)
            Dim nl = Environment.NewLine
            Dim msg = String.Format("{0} ausgewählte Prozesse wirklich beenden?{3}{3}VRAM: {1:F1} MB{3}RAM: {2:F1} MB{3}CPU (Summe, geschätzt): {4:F1} %{3}{3}Hinweis: Prozesse mit ungespeichertem Zustand (z. B. Browser/Editoren) können Daten verlieren.",
                checkedItems.Count, totalVram, totalRam, nl, totalCpu)
            Dim result = MessageBox.Show(msg, "Bestätigen", MessageBoxButtons.YesNo, MessageBoxIcon.Question)
            If result <> DialogResult.Yes Then Return

            Await CloseProcesses(checkedItems)
        End Sub

        Private Async Sub btnCloseAll_Click(sender As Object, e As EventArgs)
            If _lastScanResult Is Nothing OrElse _lastScanResult.ClosableProcesses.Count = 0 Then Return

            Dim nl = Environment.NewLine
            Dim msg = String.Format("ALLE {0} schließbaren Prozesse beenden?{3}{3}VRAM: {1:F1} MB{3}RAM: {2:F1} MB{3}CPU (Summe, geschätzt): {4:F1} %{3}{3}Hinweis: Prozesse mit ungespeichertem Zustand (z. B. Browser/Editoren) können Daten verlieren.",
                _lastScanResult.ClosableProcesses.Count, _lastScanResult.TotalClosableVRAM_MB, _lastScanResult.TotalClosableRAM_MB, nl, _lastScanResult.TotalClosableCpuPercent)
            Dim result = MessageBox.Show(msg, "Bestätigen", MessageBoxButtons.YesNo, MessageBoxIcon.Warning)
            If result <> DialogResult.Yes Then Return

            Await CloseProcesses(_lastScanResult.ClosableProcesses)
        End Sub

        Private Async Function CloseProcesses(processes As List(Of ProcessInfo)) As Task
            SetInputsEnabled(False)
            btnCloseSelected.Enabled = False
            btnCloseAll.Enabled = False
            lblStatus.Text = "Beende Prozesse..."

            Try
                Dim closeResult = Await Task.Run(Function() ProcessScanner.CloseProcesses(processes))

                Dim status = String.Format("Fertig. Geschlossen: {0}, Fehlgeschlagen: {1}, freigegeben: {2:F1} MB VRAM / {3:F1} MB RAM / ~{4:F1}% CPU",
                    closeResult.Closed, closeResult.Failed, closeResult.FreedMB, closeResult.FreedRamMB, closeResult.FreedCpuApprox)
                If Not String.IsNullOrEmpty(closeResult.SnapshotPath) Then
                    status &= " | Snapshot: " & Path.GetFileName(closeResult.SnapshotPath)
                End If
                lblStatus.Text = status

                If closeResult.Errors.Count > 0 Then
                    Dim errMsg = String.Join(Environment.NewLine, closeResult.Errors.Take(10))
                    MessageBox.Show(String.Format("Fehler beim Beenden:{0}{1}", Environment.NewLine, errMsg), "Fehler", MessageBoxButtons.OK, MessageBoxIcon.Error)
                End If
            Catch ex As Exception
                lblStatus.Text = "Fehler: " & ex.Message
                MessageBox.Show(ex.Message, "Fehler", MessageBoxButtons.OK, MessageBoxIcon.Error)
            Finally
                SetInputsEnabled(True)
                UpdateButtonStates()
            End Try

            ' Rescan to update lists
            btnScan.PerformClick()
        End Function

        ' ========== CUSTOM PAINT EVENTS ==========

        Private Sub OnDrawColumnHeader(sender As Object, e As DrawListViewColumnHeaderEventArgs)
            UiThemeHelper.DrawListViewHeader(sender, e)
        End Sub

        Private Sub OnDrawSubItemClosable(sender As Object, e As DrawListViewSubItemEventArgs)
            UiThemeHelper.DrawListViewSubItem(sender, e)
        End Sub

        Private Sub OnDrawSubItemProtected(sender As Object, e As DrawListViewSubItemEventArgs)
            UiThemeHelper.DrawListViewSubItem(sender, e)
        End Sub

    End Class

End Namespace
