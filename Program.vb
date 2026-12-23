Imports System
Imports System.Windows.Forms

Friend Module EntryPoint
    <STAThread>
    Sub Main()
        Application.EnableVisualStyles()
        Application.SetCompatibleTextRenderingDefault(False)
        Application.Run(New VRAMCleanStarLite.MainForm())
    End Sub
End Module