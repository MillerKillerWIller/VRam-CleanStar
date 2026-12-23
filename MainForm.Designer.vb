Namespace VRAMCleanStarLite
    <Global.Microsoft.VisualBasic.CompilerServices.DesignerGenerated()>
    Partial Class MainForm
        Inherits System.Windows.Forms.Form

    Private components As System.ComponentModel.IContainer

    Protected Overrides Sub Dispose(disposing As Boolean)
        If disposing AndAlso components IsNot Nothing Then
            components.Dispose()
        End If
        MyBase.Dispose(disposing)
    End Sub

    Private Sub InitializeComponent()
        Me.components = New System.ComponentModel.Container()
        Me.splitContainer = New System.Windows.Forms.SplitContainer()
        Me.lvClosable = New System.Windows.Forms.ListView()
        Me.chClosablePid = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.chClosableName = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.chClosableVRAM = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.chClosableWindow = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.lvProtected = New System.Windows.Forms.ListView()
        Me.chProtectedPid = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.chProtectedName = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.chProtectedVRAM = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.chProtectedReason = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.chProtectedWindow = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.panelTop = New System.Windows.Forms.Panel()
        Me.lblAdapters = New System.Windows.Forms.Label()
        Me.numMinMB = New System.Windows.Forms.NumericUpDown()
        Me.lblMinMB = New System.Windows.Forms.Label()
        Me.btnScan = New System.Windows.Forms.Button()
        Me.panelBottom = New System.Windows.Forms.Panel()
        Me.btnCloseAll = New System.Windows.Forms.Button()
        Me.btnCloseSelected = New System.Windows.Forms.Button()
        Me.lblStatus = New System.Windows.Forms.Label()
        Me.lblTotalClosable = New System.Windows.Forms.Label()
        Me.lblTotalProtected = New System.Windows.Forms.Label()
        CType(Me.splitContainer, System.ComponentModel.ISupportInitialize).BeginInit()
        Me.splitContainer.Panel1.SuspendLayout()
        Me.splitContainer.Panel2.SuspendLayout()
        Me.splitContainer.SuspendLayout()
        CType(Me.numMinMB, System.ComponentModel.ISupportInitialize).BeginInit()
        Me.panelTop.SuspendLayout()
        Me.panelBottom.SuspendLayout()
        Me.SuspendLayout()
        '
        'splitContainer
        '
        Me.splitContainer.Dock = System.Windows.Forms.DockStyle.Fill
        Me.splitContainer.Location = New System.Drawing.Point(0, 55)
        Me.splitContainer.Name = "splitContainer"
        Me.splitContainer.Orientation = System.Windows.Forms.Orientation.Horizontal
        '
        'splitContainer.Panel1
        '
        Me.splitContainer.Panel1.Controls.Add(Me.lvClosable)
        Me.splitContainer.Panel1.Padding = New System.Windows.Forms.Padding(0, 28, 0, 0)
        Me.splitContainer.Panel1MinSize = 150
        '
        'splitContainer.Panel2
        '
        Me.splitContainer.Panel2.Controls.Add(Me.lvProtected)
        Me.splitContainer.Panel2.Padding = New System.Windows.Forms.Padding(0, 28, 0, 0)
        Me.splitContainer.Panel2MinSize = 120
        Me.splitContainer.Size = New System.Drawing.Size(884, 407)
        Me.splitContainer.SplitterDistance = 220
        Me.splitContainer.TabIndex = 0
        Me.splitContainer.SplitterWidth = 1
        '
        'lvClosable
        '
        Me.lvClosable.CheckBoxes = True
        Me.lvClosable.Columns.AddRange(New System.Windows.Forms.ColumnHeader() {Me.chClosablePid, Me.chClosableName, Me.chClosableVRAM, Me.chClosableWindow})
        Me.lvClosable.Dock = System.Windows.Forms.DockStyle.Fill
        Me.lvClosable.FullRowSelect = True
        Me.lvClosable.GridLines = False
        Me.lvClosable.HeaderStyle = System.Windows.Forms.ColumnHeaderStyle.Nonclickable
        Me.lvClosable.HideSelection = False
        Me.lvClosable.Location = New System.Drawing.Point(0, 28)
        Me.lvClosable.Name = "lvClosable"
        Me.lvClosable.OwnerDraw = True
        Me.lvClosable.Size = New System.Drawing.Size(884, 192)
        Me.lvClosable.TabIndex = 0
        Me.lvClosable.UseCompatibleStateImageBehavior = False
        Me.lvClosable.View = System.Windows.Forms.View.Details
        '
        'chClosablePid
        '
        Me.chClosablePid.Text = ""
        Me.chClosablePid.Width = 44
        '
        'chClosableName
        '
        Me.chClosableName.Text = "Prozess"
        Me.chClosableName.Width = 200
        '
        'chClosableVRAM
        '
        Me.chClosableVRAM.Text = "VRAM (MB)"
        Me.chClosableVRAM.TextAlign = System.Windows.Forms.HorizontalAlignment.Right
        Me.chClosableVRAM.Width = 110
        '
        'chClosableWindow
        '
        Me.chClosableWindow.Text = "Fenstertitel"
        Me.chClosableWindow.Width = 400
        '
        'lvProtected
        '
        Me.lvProtected.CheckBoxes = False
        Me.lvProtected.Columns.AddRange(New System.Windows.Forms.ColumnHeader() {Me.chProtectedPid, Me.chProtectedName, Me.chProtectedVRAM, Me.chProtectedReason, Me.chProtectedWindow})
        Me.lvProtected.Dock = System.Windows.Forms.DockStyle.Fill
        Me.lvProtected.FullRowSelect = True
        Me.lvProtected.GridLines = False
        Me.lvProtected.HeaderStyle = System.Windows.Forms.ColumnHeaderStyle.Nonclickable
        Me.lvProtected.HideSelection = False
        Me.lvProtected.Location = New System.Drawing.Point(0, 28)
        Me.lvProtected.Name = "lvProtected"
        Me.lvProtected.OwnerDraw = True
        Me.lvProtected.Size = New System.Drawing.Size(884, 159)
        Me.lvProtected.TabIndex = 0
        Me.lvProtected.UseCompatibleStateImageBehavior = False
        Me.lvProtected.View = System.Windows.Forms.View.Details
        '
        'chProtectedPid
        '
        Me.chProtectedPid.Text = "PID"
        Me.chProtectedPid.Width = 60
        '
        'chProtectedName
        '
        Me.chProtectedName.Text = "Prozess"
        Me.chProtectedName.Width = 180
        '
        'chProtectedVRAM
        '
        Me.chProtectedVRAM.Text = "VRAM (MB)"
        Me.chProtectedVRAM.TextAlign = System.Windows.Forms.HorizontalAlignment.Right
        Me.chProtectedVRAM.Width = 110
        '
        'chProtectedReason
        '
        Me.chProtectedReason.Text = "Grund"
        Me.chProtectedReason.Width = 200
        '
        'chProtectedWindow
        '
        Me.chProtectedWindow.Text = "Fenstertitel"
        Me.chProtectedWindow.Width = 300
        '
        'panelTop
        '
        Me.panelTop.Controls.Add(Me.lblAdapters)
        Me.panelTop.Controls.Add(Me.numMinMB)
        Me.panelTop.Controls.Add(Me.lblMinMB)
        Me.panelTop.Controls.Add(Me.btnScan)
        Me.panelTop.Dock = System.Windows.Forms.DockStyle.Top
        Me.panelTop.Location = New System.Drawing.Point(0, 0)
        Me.panelTop.Name = "panelTop"
        Me.panelTop.Padding = New System.Windows.Forms.Padding(16, 12, 16, 12)
        Me.panelTop.Size = New System.Drawing.Size(884, 55)
        Me.panelTop.TabIndex = 1
        '
        'lblAdapters
        '
        Me.lblAdapters.Anchor = CType((System.Windows.Forms.AnchorStyles.Top Or System.Windows.Forms.AnchorStyles.Right), System.Windows.Forms.AnchorStyles)
        Me.lblAdapters.AutoSize = True
        Me.lblAdapters.Location = New System.Drawing.Point(550, 18)
        Me.lblAdapters.Name = "lblAdapters"
        Me.lblAdapters.Size = New System.Drawing.Size(118, 15)
        Me.lblAdapters.TabIndex = 3
        Me.lblAdapters.Text = "GPU-Adapter: -"
        '
        'numMinMB
        '
        Me.numMinMB.Location = New System.Drawing.Point(110, 14)
        Me.numMinMB.Maximum = New Decimal(New Integer() {10000, 0, 0, 0})
        Me.numMinMB.Minimum = New Decimal(New Integer() {1, 0, 0, 0})
        Me.numMinMB.Name = "numMinMB"
        Me.numMinMB.Size = New System.Drawing.Size(90, 23)
        Me.numMinMB.TabIndex = 1
        Me.numMinMB.Value = New Decimal(New Integer() {50, 0, 0, 0})
        '
        'lblMinMB
        '
        Me.lblMinMB.AutoSize = True
        Me.lblMinMB.Location = New System.Drawing.Point(16, 18)
        Me.lblMinMB.Name = "lblMinMB"
        Me.lblMinMB.Size = New System.Drawing.Size(92, 15)
        Me.lblMinMB.TabIndex = 2
        Me.lblMinMB.Text = "Min. VRAM (MB):"
        '
        'btnScan
        '
        Me.btnScan.Anchor = CType((System.Windows.Forms.AnchorStyles.Top Or System.Windows.Forms.AnchorStyles.Right), System.Windows.Forms.AnchorStyles)
        Me.btnScan.Font = New System.Drawing.Font("Segoe UI", 9.5!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.btnScan.Location = New System.Drawing.Point(780, 10)
        Me.btnScan.Name = "btnScan"
        Me.btnScan.Size = New System.Drawing.Size(88, 36)
        Me.btnScan.TabIndex = 0
        Me.btnScan.Text = "SCAN"
        Me.btnScan.UseVisualStyleBackColor = True
        '
        'panelBottom
        '
        Me.panelBottom.Controls.Add(Me.btnCloseAll)
        Me.panelBottom.Controls.Add(Me.btnCloseSelected)
        Me.panelBottom.Controls.Add(Me.lblStatus)
        Me.panelBottom.Controls.Add(Me.lblTotalClosable)
        Me.panelBottom.Controls.Add(Me.lblTotalProtected)
        Me.panelBottom.Dock = System.Windows.Forms.DockStyle.Bottom
        Me.panelBottom.Location = New System.Drawing.Point(0, 462)
        Me.panelBottom.Name = "panelBottom"
        Me.panelBottom.Padding = New System.Windows.Forms.Padding(16, 10, 16, 10)
        Me.panelBottom.Size = New System.Drawing.Size(884, 65)
        Me.panelBottom.TabIndex = 2
        '
        'btnCloseAll
        '
        Me.btnCloseAll.Anchor = CType((System.Windows.Forms.AnchorStyles.Bottom Or System.Windows.Forms.AnchorStyles.Right), System.Windows.Forms.AnchorStyles)
        Me.btnCloseAll.Enabled = False
        Me.btnCloseAll.Font = New System.Drawing.Font("Segoe UI", 9.5!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.btnCloseAll.Location = New System.Drawing.Point(780, 14)
        Me.btnCloseAll.MinimumSize = New System.Drawing.Size(130, 36)
        Me.btnCloseAll.Name = "btnCloseAll"
        Me.btnCloseAll.Size = New System.Drawing.Size(130, 36)
        Me.btnCloseAll.TabIndex = 4
        Me.btnCloseAll.Text = "ALLES SCHLIESSEN"
        Me.btnCloseAll.UseVisualStyleBackColor = True
        '
        'btnCloseSelected
        '
        Me.btnCloseSelected.Anchor = CType((System.Windows.Forms.AnchorStyles.Bottom Or System.Windows.Forms.AnchorStyles.Right), System.Windows.Forms.AnchorStyles)
        Me.btnCloseSelected.Enabled = False
        Me.btnCloseSelected.Font = New System.Drawing.Font("Segoe UI", 9.5!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.btnCloseSelected.Location = New System.Drawing.Point(630, 14)
        Me.btnCloseSelected.MinimumSize = New System.Drawing.Size(140, 36)
        Me.btnCloseSelected.Name = "btnCloseSelected"
        Me.btnCloseSelected.Size = New System.Drawing.Size(140, 36)
        Me.btnCloseSelected.TabIndex = 3
        Me.btnCloseSelected.Text = "AUSGEWÄHLTE"
        Me.btnCloseSelected.UseVisualStyleBackColor = True
        '
        'lblStatus
        '
        Me.lblStatus.Anchor = CType(((System.Windows.Forms.AnchorStyles.Bottom Or System.Windows.Forms.AnchorStyles.Left) _
            Or System.Windows.Forms.AnchorStyles.Right), System.Windows.Forms.AnchorStyles)
        Me.lblStatus.AutoSize = True
        Me.lblStatus.Location = New System.Drawing.Point(460, 20)
        Me.lblStatus.Name = "lblStatus"
        Me.lblStatus.Size = New System.Drawing.Size(150, 15)
        Me.lblStatus.TabIndex = 2
        Me.lblStatus.Text = "Bereit. Klicken Sie SCAN."
        Me.lblStatus.Visible = False
        '
        'lblTotalClosable
        '
        Me.lblTotalClosable.Anchor = CType((System.Windows.Forms.AnchorStyles.Bottom Or System.Windows.Forms.AnchorStyles.Left), System.Windows.Forms.AnchorStyles)
        Me.lblTotalClosable.AutoSize = True
        Me.lblTotalClosable.Font = New System.Drawing.Font("Segoe UI", 9.0!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.lblTotalClosable.Location = New System.Drawing.Point(16, 10)
        Me.lblTotalClosable.Name = "lblTotalClosable"
        Me.lblTotalClosable.Size = New System.Drawing.Size(124, 15)
        Me.lblTotalClosable.TabIndex = 0
        Me.lblTotalClosable.Text = "Schließbar: 0 MB (0)"
        Me.lblTotalClosable.Visible = False
        '
        'lblTotalProtected
        '
        Me.lblTotalProtected.Anchor = CType((System.Windows.Forms.AnchorStyles.Bottom Or System.Windows.Forms.AnchorStyles.Left), System.Windows.Forms.AnchorStyles)
        Me.lblTotalProtected.AutoSize = True
        Me.lblTotalProtected.Font = New System.Drawing.Font("Segoe UI", 9.0!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.lblTotalProtected.Location = New System.Drawing.Point(16, 30)
        Me.lblTotalProtected.Name = "lblTotalProtected"
        Me.lblTotalProtected.Size = New System.Drawing.Size(136, 15)
        Me.lblTotalProtected.TabIndex = 1
        Me.lblTotalProtected.Text = "Geschützt: 0 MB (0)"
        Me.lblTotalProtected.Visible = False
        '
        'MainForm
        '
        Me.AutoScaleDimensions = New System.Drawing.SizeF(7.0!, 15.0!)
        Me.AutoScaleMode = System.Windows.Forms.AutoScaleMode.Font
        Me.ClientSize = New System.Drawing.Size(884, 527)
        Me.Controls.Add(Me.splitContainer)
        Me.Controls.Add(Me.panelBottom)
        Me.Controls.Add(Me.panelTop)
        Me.Font = New System.Drawing.Font("Segoe UI", 9.0!, System.Drawing.FontStyle.Regular, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.Icon = New System.Drawing.Icon("VramClear.ico")
        Me.MinimumSize = New System.Drawing.Size(700, 500)
        Me.Name = "MainForm"
        Me.StartPosition = System.Windows.Forms.FormStartPosition.CenterScreen
        Me.Text = "VRAM-CleanStar Lite+"
        Me.splitContainer.Panel1.ResumeLayout(False)
        Me.splitContainer.Panel2.ResumeLayout(False)
        CType(Me.splitContainer, System.ComponentModel.ISupportInitialize).EndInit()
        Me.splitContainer.ResumeLayout(False)
        CType(Me.numMinMB, System.ComponentModel.ISupportInitialize).EndInit()
        Me.panelTop.ResumeLayout(False)
        Me.panelTop.PerformLayout()
        Me.panelBottom.ResumeLayout(False)
        Me.panelBottom.PerformLayout()
        Me.ResumeLayout(False)

    End Sub

    Friend WithEvents splitContainer As System.Windows.Forms.SplitContainer
    Friend WithEvents lvClosable As System.Windows.Forms.ListView
    Friend WithEvents chClosablePid As System.Windows.Forms.ColumnHeader
    Friend WithEvents chClosableName As System.Windows.Forms.ColumnHeader
    Friend WithEvents chClosableVRAM As System.Windows.Forms.ColumnHeader
    Friend WithEvents chClosableWindow As System.Windows.Forms.ColumnHeader
    Friend WithEvents lvProtected As System.Windows.Forms.ListView
    Friend WithEvents chProtectedPid As System.Windows.Forms.ColumnHeader
    Friend WithEvents chProtectedName As System.Windows.Forms.ColumnHeader
    Friend WithEvents chProtectedVRAM As System.Windows.Forms.ColumnHeader
    Friend WithEvents chProtectedReason As System.Windows.Forms.ColumnHeader
    Friend WithEvents chProtectedWindow As System.Windows.Forms.ColumnHeader
    Friend WithEvents panelTop As System.Windows.Forms.Panel
    Friend WithEvents lblAdapters As System.Windows.Forms.Label
    Friend WithEvents numMinMB As System.Windows.Forms.NumericUpDown
    Friend WithEvents lblMinMB As System.Windows.Forms.Label
    Friend WithEvents btnScan As System.Windows.Forms.Button
    Friend WithEvents panelBottom As System.Windows.Forms.Panel
    Friend WithEvents btnCloseAll As System.Windows.Forms.Button
    Friend WithEvents btnCloseSelected As System.Windows.Forms.Button
    Friend WithEvents lblStatus As System.Windows.Forms.Label
    Friend WithEvents lblTotalClosable As System.Windows.Forms.Label
    Friend WithEvents lblTotalProtected As System.Windows.Forms.Label

End Class
End Namespace