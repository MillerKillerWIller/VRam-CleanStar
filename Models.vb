Imports System.Collections.Generic

Namespace VRAMCleanStarLite

    Public Class ProcessInfo
        Public Property Pid As Integer
        Public Property Name As String
        Public Property NameKey As String
        Public Property Path As String
        Public Property VRAM_MB As Double
        Public Property MainWindowTitle As String
        Public Property Reason As String ' For protected processes
    End Class

    Public Class ScanResult
        Public Property ClosableProcesses As New List(Of ProcessInfo)
        Public Property ProtectedProcesses As New List(Of ProcessInfo)
        Public Property TotalClosableVRAM_MB As Double
        Public Property TotalProtectedVRAM_MB As Double
        Public Property AdapterNames As New List(Of String)
        Public Property ErrorMessage As String = ""
    End Class

End Namespace