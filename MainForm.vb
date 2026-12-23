Imports System
Imports System.Collections.Generic
Imports System.Diagnostics
Imports System.Drawing
Imports System.Linq
Imports System.Reflection
Imports System.Threading.Tasks
Imports System.Windows.Forms

Namespace VRAMCleanStarLite

    Partial Public Class MainForm
        Inherits Form

        Private _lastScanResult As ScanResult

        Public Sub New()
            InitializeComponent()
            SetupUI()
            WireEvents()
        End Sub

        Private Sub WireEvents()
            AddHandler btnScan.Click, AddressOf btnScan_Click
            AddHandler lvClosable.ItemChecked, AddressOf lvClosable_ItemChecked
            AddHandler btnCloseSelected.Click, AddressOf btnCloseSelected_Click
            AddHandler btnCloseAll.Click, AddressOf btnCloseAll_Click
        End Sub

        Private Sub SetupUI()
            ' Double buffering for smooth scrolling
            GetType(ListView).InvokeMember("DoubleBuffered",
                BindingFlags.NonPublic Or BindingFlags.Instance Or BindingFlags.SetProperty,
                Nothing, lvClosable, New Object() {True})
            GetType(ListView).InvokeMember("DoubleBuffered",
                BindingFlags.NonPublic Or BindingFlags.Instance Or BindingFlags.SetProperty,
                Nothing, lvProtected, New Object() {True})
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
                    lblStatus.Text = $"Fertig. {_lastScanResult.ClosableProcesses.Count} schließbar, {_lastScanResult.ProtectedProcesses.Count} geschützt."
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
                item.ForeColor = Color.Gray
                item.Tag = p
                lvProtected.Items.Add(item)
            Next

            lvClosable.EndUpdate()
            lvProtected.EndUpdate()

            lblTotalClosable.Text = $"Schließbar: {_lastScanResult.TotalClosableVRAM_MB:F1} MB ({_lastScanResult.ClosableProcesses.Count})"
            lblTotalProtected.Text = $"Geschützt: {_lastScanResult.TotalProtectedVRAM_MB:F1} MB ({_lastScanResult.ProtectedProcesses.Count})"
        End Sub

        Private Sub UpdateButtonStates()
            Dim hasChecked = lvClosable.CheckedItems.Count > 0
            Dim hasClosable = _lastScanResult IsNot Nothing AndAlso _lastScanResult.ClosableProcesses.Count > 0

            btnCloseSelected.Enabled = hasChecked
            btnCloseAll.Enabled = hasClosable
        End Sub

        Private Sub lvClosable_ItemChecked(sender As Object, e As ItemCheckedEventArgs)
            UpdateButtonStates()
        End Sub

        Private Async Sub btnCloseSelected_Click(sender As Object, e As EventArgs)
            Dim checkedItems = lvClosable.CheckedItems.Cast(Of ListViewItem)().Select(Function(i) CType(i.Tag, ProcessInfo)).ToList()
            If checkedItems.Count = 0 Then Return

            Dim result = MessageBox.Show(
                $"{checkedItems.Count} ausgewählte Prozesse wirklich beenden?",
                "Bestätigen", MessageBoxButtons.YesNo, MessageBoxIcon.Question)
            If result <> DialogResult.Yes Then Return

            Await CloseProcesses(checkedItems)
        End Sub

        Private Async Sub btnCloseAll_Click(sender As Object, e As EventArgs)
            If _lastScanResult Is Nothing OrElse _lastScanResult.ClosableProcesses.Count = 0 Then Return

            Dim result = MessageBox.Show(
                $"ALLE {_lastScanResult.ClosableProcesses.Count} schließbaren Prozesse beenden? ({_lastScanResult.TotalClosableVRAM_MB:F1} MB VRAM)",
                "Bestätigen", MessageBoxButtons.YesNo, MessageBoxIcon.Warning)
            If result <> DialogResult.Yes Then Return

            Await CloseProcesses(_lastScanResult.ClosableProcesses)
        End Sub

        Private Async Function CloseProcesses(processes As List(Of ProcessInfo)) As Task
            btnScan.Enabled = False
            btnCloseSelected.Enabled = False
            btnCloseAll.Enabled = False
            lblStatus.Text = "Beende Prozesse..."

            Dim closeResult = Await Task.Run(Function() ProcessScanner.CloseProcesses(processes))

            lblStatus.Text = $"Fertig. Geschlossen: {closeResult.Closed}, Fehlgeschlagen: {closeResult.Failed}, VRAM freigegeben: {closeResult.FreedMB:F1} MB"

            If closeResult.Errors.Count > 0 Then
                Dim errMsg = String.Join(Environment.NewLine, closeResult.Errors.Take(10))
                MessageBox.Show($"Fehler beim Beenden:{Environment.NewLine}{errMsg}", "Fehler", MessageBoxButtons.OK, MessageBoxIcon.Error)
            End If

            ' Rescan to update lists
            btnScan.PerformClick()
        End Function

    End Class

End Namespace