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

            ' Section Headers (Labels oben auf den Panels)
            ' Werden in PopulateLists aktualisiert

            ' Bottom Panel
            panelTop.BackColor = UiThemeHelper.ColorBg
            panelBottom.BackColor = UiThemeHelper.ColorBg
            UiThemeHelper.StyleLabelMuted(lblStatus)

            ' Buttons
            UiThemeHelper.StyleRoundedButton(btnCloseSelected,
                UiThemeHelper.ColorAccentCloseSelected,
                UiThemeHelper.ColorAccentCloseSelectedHover,
                UiThemeHelper.ColorAccentCloseSelectedPressed)

            UiThemeHelper.StyleRoundedButton(btnCloseAll,
                UiThemeHelper.ColorAccentCloseAll,
                UiThemeHelper.ColorAccentCloseAllHover,
                UiThemeHelper.ColorAccentCloseAllPressed)

            ' Summary Labels
            lblTotalClosable.Font = UiThemeHelper.FontBody
            lblTotalClosable.ForeColor = UiThemeHelper.ColorAccentScan
            lblTotalClosable.BackColor = Color.Transparent
            lblTotalClosable.AutoSize = True

            lblTotalProtected.Font = UiThemeHelper.FontBody
            lblTotalProtected.ForeColor = UiThemeHelper.ColorSectionProtected
            lblTotalProtected.BackColor = Color.Transparent
            lblTotalProtected.AutoSize = True

            ' Draw-Events für ListViews
            AddHandler lvClosable.DrawColumnHeader, AddressOf OnDrawColumnHeader
            AddHandler lvClosable.DrawSubItem, AddressOf OnDrawSubItemClosable
            AddHandler lvProtected.DrawColumnHeader, AddressOf OnDrawColumnHeader
            AddHandler lvProtected.DrawSubItem, AddressOf OnDrawSubItemProtected

            ' Panel Paint für Section Headers und Footer
            AddHandler splitContainer.Panel1.Paint, AddressOf OnPanel1Paint
            AddHandler splitContainer.Panel2.Paint, AddressOf OnPanel2Paint
            AddHandler panelBottom.Paint, AddressOf OnPanelBottomPaint

            ' Resize-Handling für Invalidate
            AddHandler Me.Resize, Sub() InvalidatePanels()
            AddHandler splitContainer.SplitterMoved, Sub() InvalidatePanels()
        End Sub

        Private Sub InvalidatePanels()
            splitContainer.Panel1.Invalidate()
            splitContainer.Panel2.Invalidate()
            panelBottom.Invalidate()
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
            chClosablePid.Width = 60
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
            lblTotalClosable.Text = "Schließbar: 0 MB (0)"
            lblTotalProtected.Text = "Geschützt: 0 MB (0)"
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

            lblTotalClosable.Text = String.Format("Schließbar: {0:F1} MB ({1})", _lastScanResult.TotalClosableVRAM_MB, _lastScanResult.ClosableProcesses.Count)
            lblTotalProtected.Text = String.Format("Geschützt: {0:F1} MB ({1})", _lastScanResult.TotalProtectedVRAM_MB, _lastScanResult.ProtectedProcesses.Count)

            InvalidatePanels()
        End Sub

        Private Sub AutoSizeColumns()
            ' lvClosable: PID, Name, VRAM, Window
            lvClosable.AutoResizeColumns(ColumnHeaderAutoResizeStyle.HeaderSize)
            chClosableWindow.Width = -2 ' Fill remaining space

            ' lvProtected: PID, Name, VRAM, Reason, Window
            lvProtected.AutoResizeColumns(ColumnHeaderAutoResizeStyle.HeaderSize)
            chProtectedWindow.Width = -2 ' Fill remaining space
        End Sub

        Private Sub UpdateSectionHeaders()
            ' Text wird im Paint-Event gezeichnet (lblClosable/lblProtected sind nicht mehr nötig)
            ' Wir nutzen die Panel-Paint Events statt Labels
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

        Private Sub OnPanel1Paint(sender As Object, e As PaintEventArgs)
            Dim g = e.Graphics
            Dim count = If(_lastScanResult IsNot Nothing AndAlso _lastScanResult.ClosableProcesses IsNot Nothing, _lastScanResult.ClosableProcesses.Count, 0)
            Dim text = String.Format("SCHLIEßBARE PROZESSE  ({0})", count)
            DrawSectionHeader(g, splitContainer.Panel1.ClientRectangle, text,
                UiThemeHelper.ColorSectionClosable, isTopPanel:=True)
        End Sub

        Private Sub OnPanel2Paint(sender As Object, e As PaintEventArgs)
            Dim g = e.Graphics
            Dim count = If(_lastScanResult IsNot Nothing AndAlso _lastScanResult.ProtectedProcesses IsNot Nothing, _lastScanResult.ProtectedProcesses.Count, 0)
            Dim text = String.Format("GESCHÜTZTE PROZESSE  ({0})", count)
            DrawSectionHeader(g, splitContainer.Panel2.ClientRectangle, text,
                UiThemeHelper.ColorSectionProtected, isTopPanel:=False)
        End Sub

        Private Sub DrawSectionHeader(g As Graphics, bounds As Rectangle, text As String, indicatorColor As Color, isTopPanel As Boolean)
            g.SmoothingMode = SmoothingMode.AntiAlias
            g.TextRenderingHint = Drawing.Text.TextRenderingHint.ClearTypeGridFit

            Dim headerHeight As Integer = UiThemeHelper.HeaderHeight
            Dim padding As Integer = 12
            Dim indicatorWidth As Integer = 4

            ' Hintergrund
            Using bgBrush = New SolidBrush(UiThemeHelper.ColorCard)
                g.FillRectangle(bgBrush, 0, 0, bounds.Width, headerHeight)
            End Using

            ' Farb-Indikator links
            Using indBrush = New SolidBrush(indicatorColor)
                g.FillRectangle(indBrush, padding, padding, indicatorWidth, headerHeight - 2 * padding)
            End Using

            ' Text
            Dim textRect = New Rectangle(padding + indicatorWidth + 8, 0, bounds.Width - padding * 2 - indicatorWidth - 16, headerHeight)
            TextRenderer.DrawText(g, text, UiThemeHelper.FontSectionHeader, textRect, UiThemeHelper.ColorTextPrimary,
                TextFormatFlags.Left Or TextFormatFlags.VerticalCenter Or TextFormatFlags.NoPrefix)

            ' Trennlinie unten
            Using pen = New Pen(UiThemeHelper.ColorBorder)
                g.DrawLine(pen, 0, headerHeight, bounds.Width, headerHeight)
            End Using
        End Sub

        Private Sub OnPanelBottomPaint(sender As Object, e As PaintEventArgs)
            If _lastScanResult Is Nothing Then Return

            Dim g = e.Graphics
            g.SmoothingMode = SmoothingMode.AntiAlias
            g.TextRenderingHint = Drawing.Text.TextRenderingHint.ClearTypeGridFit

            Dim bounds = panelBottom.ClientRectangle
            Dim y = bounds.Top + 8

            ' Stat-Badges zeichnen
            Dim badgeY = y
            Dim x = UiThemeHelper.PaddingOuter.Left

            ' Schließbar Badge
            Dim closableText = String.Format("{0:F1} MB ({1})", _lastScanResult.TotalClosableVRAM_MB, _lastScanResult.ClosableProcesses.Count)
            DrawStatBadgeInline(g, x, badgeY, "Schließbar", closableText, UiThemeHelper.ColorAccentScan)
            x += 220

            ' Geschützt Badge
            Dim protectedText = String.Format("{0:F1} MB ({1})", _lastScanResult.TotalProtectedVRAM_MB, _lastScanResult.ProtectedProcesses.Count)
            DrawStatBadgeInline(g, x, badgeY, "Geschützt", protectedText, UiThemeHelper.ColorSectionProtected)
            x += 220

            ' Status-Text (rechts)
            Dim statusText = lblStatus.Text
            If Not String.IsNullOrEmpty(statusText) Then
                Dim statusRect = New Rectangle(x, badgeY, bounds.Right - x - 10, 32)
                TextRenderer.DrawText(g, statusText, UiThemeHelper.FontBodySmall, statusRect,
                    UiThemeHelper.ColorTextMuted, TextFormatFlags.Left Or TextFormatFlags.VerticalCenter Or TextFormatFlags.NoPrefix)
            End If
        End Sub

        Private Sub DrawStatBadgeInline(g As Graphics, x As Integer, y As Integer, label As String, value As String, valueColor As Color)
            Dim labelSize = TextRenderer.MeasureText(label, UiThemeHelper.FontBodySmall)
            Dim valueSize = TextRenderer.MeasureText(value, UiThemeHelper.FontBody)
            Dim badgeWidth = labelSize.Width + valueSize.Width + 24
            Dim badgeHeight = 32
            Dim badgeRect = New Rectangle(x, y, badgeWidth, badgeHeight)
            Dim radius = badgeHeight \ 2

            ' Hintergrund
            Using path = UiThemeHelper.CreateRoundedRect(badgeRect, radius)
                Using brush = New SolidBrush(UiThemeHelper.ColorCard)
                    g.SmoothingMode = SmoothingMode.AntiAlias
                    g.FillPath(brush, path)
                End Using
                Using pen = New Pen(UiThemeHelper.ColorBorder)
                    g.SmoothingMode = SmoothingMode.AntiAlias
                    g.DrawPath(pen, path)
                End Using
            End Using

            ' Label
            Dim labelRect = New Rectangle(badgeRect.Left + 10, badgeRect.Top, labelSize.Width, badgeRect.Height)
            TextRenderer.DrawText(g, label, UiThemeHelper.FontBodySmall, labelRect, UiThemeHelper.ColorTextSecondary,
                TextFormatFlags.Left Or TextFormatFlags.VerticalCenter Or TextFormatFlags.NoPrefix)

            ' Value
            Dim valueRect = New Rectangle(badgeRect.Left + 10 + labelSize.Width + 4, badgeRect.Top, valueSize.Width, badgeRect.Height)
            TextRenderer.DrawText(g, value, UiThemeHelper.FontBody, valueRect, valueColor,
                TextFormatFlags.Left Or TextFormatFlags.VerticalCenter Or TextFormatFlags.NoPrefix)
        End Sub

    End Class

End Namespace