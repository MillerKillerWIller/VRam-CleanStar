Imports System
Imports System.Collections.Generic
Imports System.Diagnostics
Imports System.Drawing
Imports System.Drawing.Drawing2D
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
            UiThemeHelper.StyleLabelSecondary(lblAdapters)
            UiThemeHelper.StyleLabelPrimary(lblMinMB)
            UiThemeHelper.StyleNumericUpDown(numMinMB)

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
            lbl.Font = UiThemeHelper.FontBody
            lbl.Padding = New Padding(12, 0, 12, 0)
            lbl.MinimumSize = New Size(160, 32)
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

            ' Spaltenbreiten initial setzen
            ConfigureColumns()
        End Sub

        Private Sub ConfigureColumns()
            ' lvClosable: PID, Name, VRAM, Window
            chClosablePid.Width = 44
            chClosableName.Width = 200
            chClosableVRAM.Width = 110
            chClosableVRAM.TextAlign = HorizontalAlignment.Right
            chClosableWindow.Width = -2 ' Fill

            ' lvProtected: PID, Name, VRAM, Reason, Window
            chProtectedPid.Width = 60
            chProtectedName.Width = 180
            chProtectedVRAM.Width = 110
            chProtectedVRAM.TextAlign = HorizontalAlignment.Right
            chProtectedReason.Width = 200
            chProtectedWindow.Width = -2 ' Fill
        End Sub

        Private Async Sub btnScan_Click(sender As Object, e As EventArgs)
            btnScan.Enabled = False
            btnScan.Text = "SCAN..."
            lblStatus.Text = "Scanne GPU-Prozesse..."
            lvClosable.Items.Clear()
            lvProtected.Items.Clear()
            lblBadgeClosable.Text = "Schließbar: 0 MB (0)"
            lblBadgeProtected.Text = "Geschützt: 0 MB (0)"
            lblAdapters.Text = "GPU-Adapter: -"

            Try
                Dim minMB = CDbl(numMinMB.Value)
                _lastScanResult = Await Task.Run(Function() ProcessScanner.Scan(minMB))

                If Not String.IsNullOrEmpty(_lastScanResult.ErrorMessage) Then
                    lblStatus.Text = "Fehler: " & _lastScanResult.ErrorMessage
                Else
                    PopulateLists()
                    lblAdapters.Text = "GPU-Adapter: " & String.Join(", ", _lastScanResult.AdapterNames)
                    lblStatus.Text = String.Format("Fertig. {0} schließbar, {1} geschützt.", _lastScanResult.ClosableProcesses.Count, _lastScanResult.ProtectedProcesses.Count)
                End If
            Catch ex As Exception
                lblStatus.Text = "Fehler: " & ex.Message
            Finally
                btnScan.Enabled = True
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
                item.SubItems.Add(If(String.IsNullOrEmpty(p.MainWindowTitle), "", p.MainWindowTitle))
                item.Tag = p
                lvClosable.Items.Add(item)
            Next

            For Each p In _lastScanResult.ProtectedProcesses
                Dim item As New ListViewItem(p.Pid.ToString())
                item.SubItems.Add(p.NameKey)
                item.SubItems.Add(p.VRAM_MB.ToString("F1"))
                item.SubItems.Add(p.Reason)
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

            lblBadgeClosable.Text = String.Format("Schließbar: {0:F1} MB ({1})", _lastScanResult.TotalClosableVRAM_MB, _lastScanResult.ClosableProcesses.Count)
            lblBadgeProtected.Text = String.Format("Geschützt: {0:F1} MB ({1})", _lastScanResult.TotalProtectedVRAM_MB, _lastScanResult.ProtectedProcesses.Count)
        End Sub

        Private Sub AutoSizeColumns()
            ' lvClosable: PID (checkbox), Name, VRAM, Window
            lvClosable.AutoResizeColumns(ColumnHeaderAutoResizeStyle.HeaderSize)
            chClosablePid.Width = 44 ' Fixed for checkbox
            chClosableVRAM.Width = 110
            chClosableWindow.Width = -2 ' Fill remaining space

            ' lvProtected: PID, Name, VRAM, Reason, Window
            lvProtected.AutoResizeColumns(ColumnHeaderAutoResizeStyle.HeaderSize)
            chProtectedVRAM.Width = 110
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

            Dim msg = String.Format("{0} ausgewählte Prozesse wirklich beenden?", checkedItems.Count)
            Dim result = MessageBox.Show(msg, "Bestätigen", MessageBoxButtons.YesNo, MessageBoxIcon.Question)
            If result <> DialogResult.Yes Then Return

            Await CloseProcesses(checkedItems)
        End Sub

        Private Async Sub btnCloseAll_Click(sender As Object, e As EventArgs)
            If _lastScanResult Is Nothing OrElse _lastScanResult.ClosableProcesses.Count = 0 Then Return

            Dim msg = String.Format("ALLE {0} schließbaren Prozesse beenden? ({1:F1} MB VRAM)", 
                _lastScanResult.ClosableProcesses.Count, _lastScanResult.TotalClosableVRAM_MB)
            Dim result = MessageBox.Show(msg, "Bestätigen", MessageBoxButtons.YesNo, MessageBoxIcon.Warning)
            If result <> DialogResult.Yes Then Return

            Await CloseProcesses(_lastScanResult.ClosableProcesses)
        End Sub

        Private Async Function CloseProcesses(processes As List(Of ProcessInfo)) As Task
            btnScan.Enabled = False
            btnCloseSelected.Enabled = False
            btnCloseAll.Enabled = False
            lblStatus.Text = "Beende Prozesse..."

            Dim closeResult = Await Task.Run(Function() ProcessScanner.CloseProcesses(processes))

            lblStatus.Text = String.Format("Fertig. Geschlossen: {0}, Fehlgeschlagen: {1}, VRAM freigegeben: {2:F1} MB", 
                closeResult.Closed, closeResult.Failed, closeResult.FreedMB)

            If closeResult.Errors.Count > 0 Then
                Dim errMsg = String.Join(Environment.NewLine, closeResult.Errors.Take(10))
                MessageBox.Show(String.Format("Fehler beim Beenden:{0}{1}", Environment.NewLine, errMsg), "Fehler", MessageBoxButtons.OK, MessageBoxIcon.Error)
            End If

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