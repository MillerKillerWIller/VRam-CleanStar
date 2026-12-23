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
        Me.tlpClosable = New System.Windows.Forms.TableLayoutPanel()
        Me.lblClosableHeader = New System.Windows.Forms.Label()
        Me.lvClosable = New System.Windows.Forms.ListView()
        Me.chClosablePid = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.chClosableName = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.chClosableVRAM = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.chClosableWindow = CType(New System.Windows.Forms.ColumnHeader(), System.Windows.Forms.ColumnHeader)
        Me.tlpProtected = New System.Windows.Forms.TableLayoutPanel()
        Me.lblProtectedHeader = New System.Windows.Forms.Label()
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
        Me.tlpBottom = New System.Windows.Forms.TableLayoutPanel()
        Me.pnlBadges = New System.Windows.Forms.FlowLayoutPanel()
        Me.lblBadgeClosable = New System.Windows.Forms.Label()
        Me.lblBadgeProtected = New System.Windows.Forms.Label()
        Me.lblStatus = New System.Windows.Forms.Label()
        Me.tlpButtons = New System.Windows.Forms.TableLayoutPanel()
        Me.btnCloseSelected = New System.Windows.Forms.Button()
        Me.btnCloseAll = New System.Windows.Forms.Button()
        CType(Me.splitContainer, System.ComponentModel.ISupportInitialize).BeginInit()
        Me.splitContainer.Panel1.SuspendLayout()
        Me.splitContainer.Panel2.SuspendLayout()
        Me.splitContainer.SuspendLayout()
        Me.tlpClosable.SuspendLayout()
        Me.tlpProtected.SuspendLayout()
        CType(Me.numMinMB, System.ComponentModel.ISupportInitialize).BeginInit()
        Me.panelTop.SuspendLayout()
        Me.tlpBottom.SuspendLayout()
        Me.pnlBadges.SuspendLayout()
        Me.tlpButtons.SuspendLayout()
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
        Me.splitContainer.Panel1.Controls.Add(Me.tlpClosable)
        Me.splitContainer.Panel1MinSize = 150
        Me.splitContainer.Panel1.Padding = New System.Windows.Forms.Padding(0)
        '
        'splitContainer.Panel2
        '
        Me.splitContainer.Panel2.Controls.Add(Me.tlpProtected)
        Me.splitContainer.Panel2MinSize = 120
        Me.splitContainer.Panel2.Padding = New System.Windows.Forms.Padding(0)
        Me.splitContainer.Size = New System.Drawing.Size(884, 407)
        Me.splitContainer.SplitterDistance = 220
        Me.splitContainer.SplitterWidth = 1
        Me.splitContainer.TabIndex = 0
        '
        'tlpClosable
        '
        Me.tlpClosable.ColumnCount = 1
        Me.tlpClosable.ColumnStyles.Add(New System.Windows.Forms.ColumnStyle(System.Windows.Forms.SizeType.Percent, 100.0!))
        Me.tlpClosable.Controls.Add(Me.lblClosableHeader, 0, 0)
        Me.tlpClosable.Controls.Add(Me.lvClosable, 0, 1)
        Me.tlpClosable.Dock = System.Windows.Forms.DockStyle.Fill
        Me.tlpClosable.Location = New System.Drawing.Point(0, 0)
        Me.tlpClosable.Name = "tlpClosable"
        Me.tlpClosable.RowCount = 2
        Me.tlpClosable.RowStyles.Add(New System.Windows.Forms.RowStyle(System.Windows.Forms.SizeType.Absolute, 32.0!))
        Me.tlpClosable.RowStyles.Add(New System.Windows.Forms.RowStyle(System.Windows.Forms.SizeType.Percent, 100.0!))
        Me.tlpClosable.Size = New System.Drawing.Size(884, 220)
        Me.tlpClosable.TabIndex = 0
        '
        'lblClosableHeader
        '
        Me.lblClosableHeader.BackColor = System.Drawing.Color.FromArgb(CType(CType(32, Byte), Integer), CType(CType(32, Byte), Integer), CType(CType(36, Byte), Integer))
        Me.lblClosableHeader.Dock = System.Windows.Forms.DockStyle.Fill
        Me.lblClosableHeader.Font = New System.Drawing.Font("Segoe UI", 9.5!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.lblClosableHeader.ForeColor = System.Drawing.Color.FromArgb(CType(CType(244, Byte), Integer), CType(CType(244, Byte), Integer), CType(CType(245, Byte), Integer))
        Me.lblClosableHeader.Location = New System.Drawing.Point(0, 0)
        Me.lblClosableHeader.Margin = New System.Windows.Forms.Padding(0)
        Me.lblClosableHeader.Name = "lblClosableHeader"
        Me.lblClosableHeader.Padding = New System.Windows.Forms.Padding(12, 0, 12, 0)
        Me.lblClosableHeader.Size = New System.Drawing.Size(884, 32)
        Me.lblClosableHeader.TabIndex = 0
        Me.lblClosableHeader.Text = "SCHLIEßBARE PROZESSE  (0)"
        Me.lblClosableHeader.TextAlign = System.Drawing.ContentAlignment.MiddleLeft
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
        Me.lvClosable.Location = New System.Drawing.Point(0, 32)
        Me.lvClosable.Margin = New System.Windows.Forms.Padding(0)
        Me.lvClosable.Name = "lvClosable"
        Me.lvClosable.OwnerDraw = True
        Me.lvClosable.Size = New System.Drawing.Size(884, 188)
        Me.lvClosable.TabIndex = 1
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
        'tlpProtected
        '
        Me.tlpProtected.ColumnCount = 1
        Me.tlpProtected.ColumnStyles.Add(New System.Windows.Forms.ColumnStyle(System.Windows.Forms.SizeType.Percent, 100.0!))
        Me.tlpProtected.Controls.Add(Me.lblProtectedHeader, 0, 0)
        Me.tlpProtected.Controls.Add(Me.lvProtected, 0, 1)
        Me.tlpProtected.Dock = System.Windows.Forms.DockStyle.Fill
        Me.tlpProtected.Location = New System.Drawing.Point(0, 0)
        Me.tlpProtected.Name = "tlpProtected"
        Me.tlpProtected.RowCount = 2
        Me.tlpProtected.RowStyles.Add(New System.Windows.Forms.RowStyle(System.Windows.Forms.SizeType.Absolute, 32.0!))
        Me.tlpProtected.RowStyles.Add(New System.Windows.Forms.RowStyle(System.Windows.Forms.SizeType.Percent, 100.0!))
        Me.tlpProtected.Size = New System.Drawing.Size(884, 186)
        Me.tlpProtected.TabIndex = 0
        '
        'lblProtectedHeader
        '
        Me.lblProtectedHeader.BackColor = System.Drawing.Color.FromArgb(CType(CType(32, Byte), Integer), CType(CType(32, Byte), Integer), CType(CType(36, Byte), Integer))
        Me.lblProtectedHeader.Dock = System.Windows.Forms.DockStyle.Fill
        Me.lblProtectedHeader.Font = New System.Drawing.Font("Segoe UI", 9.5!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.lblProtectedHeader.ForeColor = System.Drawing.Color.FromArgb(CType(CType(244, Byte), Integer), CType(CType(244, Byte), Integer), CType(CType(245, Byte), Integer))
        Me.lblProtectedHeader.Location = New System.Drawing.Point(0, 0)
        Me.lblProtectedHeader.Margin = New System.Windows.Forms.Padding(0)
        Me.lblProtectedHeader.Name = "lblProtectedHeader"
        Me.lblProtectedHeader.Padding = New System.Windows.Forms.Padding(12, 0, 12, 0)
        Me.lblProtectedHeader.Size = New System.Drawing.Size(884, 32)
        Me.lblProtectedHeader.TabIndex = 0
        Me.lblProtectedHeader.Text = "GESCHÜTZTE PROZESSE  (0)"
        Me.lblProtectedHeader.TextAlign = System.Drawing.ContentAlignment.MiddleLeft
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
        Me.lvProtected.Location = New System.Drawing.Point(0, 32)
        Me.lvProtected.Margin = New System.Windows.Forms.Padding(0)
        Me.lvProtected.Name = "lvProtected"
        Me.lvProtected.OwnerDraw = True
        Me.lvProtected.Size = New System.Drawing.Size(884, 154)
        Me.lvProtected.TabIndex = 1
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
        'tlpBottom
        '
        Me.tlpBottom.ColumnCount = 3
        Me.tlpBottom.ColumnStyles.Add(New System.Windows.Forms.ColumnStyle(System.Windows.Forms.SizeType.Percent, 100.0!))
        Me.tlpBottom.ColumnStyles.Add(New System.Windows.Forms.ColumnStyle(System.Windows.Forms.SizeType.Absolute, 200.0!))
        Me.tlpBottom.ColumnStyles.Add(New System.Windows.Forms.ColumnStyle(System.Windows.Forms.SizeType.Absolute, 280.0!))
        Me.tlpBottom.Controls.Add(Me.pnlBadges, 0, 0)
        Me.tlpBottom.Controls.Add(Me.lblStatus, 1, 0)
        Me.tlpBottom.Controls.Add(Me.tlpButtons, 2, 0)
        Me.tlpBottom.Dock = System.Windows.Forms.DockStyle.Bottom
        Me.tlpBottom.Location = New System.Drawing.Point(0, 462)
        Me.tlpBottom.Name = "tlpBottom"
        Me.tlpBottom.Padding = New System.Windows.Forms.Padding(16, 8, 16, 8)
        Me.tlpBottom.RowCount = 1
        Me.tlpBottom.RowStyles.Add(New System.Windows.Forms.RowStyle(System.Windows.Forms.SizeType.Percent, 100.0!))
        Me.tlpBottom.Size = New System.Drawing.Size(884, 65)
        Me.tlpBottom.TabIndex = 2
        '
        'pnlBadges
        '
        Me.pnlBadges.AutoSize = True
        Me.pnlBadges.AutoSizeMode = System.Windows.Forms.AutoSizeMode.GrowAndShrink
        Me.pnlBadges.Controls.Add(Me.lblBadgeClosable)
        Me.pnlBadges.Controls.Add(Me.lblBadgeProtected)
        Me.pnlBadges.Dock = System.Windows.Forms.DockStyle.Fill
        Me.pnlBadges.FlowDirection = System.Windows.Forms.FlowDirection.LeftToRight
        Me.pnlBadges.Location = New System.Drawing.Point(16, 8)
        Me.pnlBadges.Margin = New System.Windows.Forms.Padding(0)
        Me.pnlBadges.Name = "pnlBadges"
        Me.pnlBadges.Padding = New System.Windows.Forms.Padding(0, 4, 0, 4)
        Me.pnlBadges.Size = New System.Drawing.Size(372, 41)
        Me.pnlBadges.TabIndex = 0
        Me.pnlBadges.WrapContents = False
        '
        'lblBadgeClosable
        '
        Me.lblBadgeClosable.AutoSize = True
        Me.lblBadgeClosable.BackColor = System.Drawing.Color.FromArgb(CType(CType(32, Byte), Integer), CType(CType(32, Byte), Integer), CType(CType(36, Byte), Integer))
        Me.lblBadgeClosable.Font = New System.Drawing.Font("Segoe UI", 9.0!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.lblBadgeClosable.ForeColor = System.Drawing.Color.FromArgb(CType(CType(59, Byte), Integer), CType(CType(130, Byte), Integer), CType(CType(246, Byte), Integer))
        Me.lblBadgeClosable.Location = New System.Drawing.Point(3, 4)
        Me.lblBadgeClosable.Margin = New System.Windows.Forms.Padding(3, 0, 8, 0)
        Me.lblBadgeClosable.MinimumSize = New System.Drawing.Size(160, 32)
        Me.lblBadgeClosable.Name = "lblBadgeClosable"
        Me.lblBadgeClosable.Padding = New System.Windows.Forms.Padding(12, 0, 12, 0)
        Me.lblBadgeClosable.Size = New System.Drawing.Size(160, 32)
        Me.lblBadgeClosable.TabIndex = 0
        Me.lblBadgeClosable.Text = "Schließbar: 0 MB (0)"
        Me.lblBadgeClosable.TextAlign = System.Drawing.ContentAlignment.MiddleLeft
        '
        'lblBadgeProtected
        '
        Me.lblBadgeProtected.AutoSize = True
        Me.lblBadgeProtected.BackColor = System.Drawing.Color.FromArgb(CType(CType(32, Byte), Integer), CType(CType(32, Byte), Integer), CType(CType(36, Byte), Integer))
        Me.lblBadgeProtected.Font = New System.Drawing.Font("Segoe UI", 9.0!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.lblBadgeProtected.ForeColor = System.Drawing.Color.FromArgb(CType(CType(245, Byte), Integer), CType(CType(158, Byte), Integer), CType(CType(11, Byte), Integer))
        Me.lblBadgeProtected.Location = New System.Drawing.Point(174, 4)
        Me.lblBadgeProtected.Margin = New System.Windows.Forms.Padding(3, 0, 3, 0)
        Me.lblBadgeProtected.MinimumSize = New System.Drawing.Size(160, 32)
        Me.lblBadgeProtected.Name = "lblBadgeProtected"
        Me.lblBadgeProtected.Padding = New System.Windows.Forms.Padding(12, 0, 12, 0)
        Me.lblBadgeProtected.Size = New System.Drawing.Size(160, 32)
        Me.lblBadgeProtected.TabIndex = 1
        Me.lblBadgeProtected.Text = "Geschützt: 0 MB (0)"
        Me.lblBadgeProtected.TextAlign = System.Drawing.ContentAlignment.MiddleLeft
        '
        'lblStatus
        '
        Me.lblStatus.Anchor = System.Windows.Forms.AnchorStyles.Left
        Me.lblStatus.AutoSize = True
        Me.lblStatus.AutoEllipsis = True
        Me.lblStatus.Font = New System.Drawing.Font("Segoe UI", 9.0!, System.Drawing.FontStyle.Regular, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.lblStatus.ForeColor = System.Drawing.Color.FromArgb(CType(CType(113, Byte), Integer), CType(CType(113, Byte), Integer), CType(CType(122, Byte), Integer))
        Me.lblStatus.Location = New System.Drawing.Point(396, 8)
        Me.lblStatus.Margin = New System.Windows.Forms.Padding(8, 0, 8, 0)
        Me.lblStatus.MaximumSize = New System.Drawing.Size(184, 0)
        Me.lblStatus.Name = "lblStatus"
        Me.lblStatus.Size = New System.Drawing.Size(150, 15)
        Me.lblStatus.TabIndex = 1
        Me.lblStatus.Text = "Bereit. Klicken Sie SCAN."
        Me.lblStatus.TextAlign = System.Drawing.ContentAlignment.MiddleLeft
        '
        'tlpButtons
        '
        Me.tlpButtons.ColumnCount = 2
        Me.tlpButtons.ColumnStyles.Add(New System.Windows.Forms.ColumnStyle(System.Windows.Forms.SizeType.Percent, 50.0!))
        Me.tlpButtons.ColumnStyles.Add(New System.Windows.Forms.ColumnStyle(System.Windows.Forms.SizeType.Percent, 50.0!))
        Me.tlpButtons.Controls.Add(Me.btnCloseSelected, 0, 0)
        Me.tlpButtons.Controls.Add(Me.btnCloseAll, 1, 0)
        Me.tlpButtons.Dock = System.Windows.Forms.DockStyle.Fill
        Me.tlpButtons.Location = New System.Drawing.Point(596, 8)
        Me.tlpButtons.Margin = New System.Windows.Forms.Padding(0)
        Me.tlpButtons.Name = "tlpButtons"
        Me.tlpButtons.RowCount = 1
        Me.tlpButtons.RowStyles.Add(New System.Windows.Forms.RowStyle(System.Windows.Forms.SizeType.Percent, 100.0!))
        Me.tlpButtons.Size = New System.Drawing.Size(272, 49)
        Me.tlpButtons.TabIndex = 2
        '
        'btnCloseSelected
        '
        Me.btnCloseSelected.Anchor = CType((System.Windows.Forms.AnchorStyles.Top Or System.Windows.Forms.AnchorStyles.Bottom Or System.Windows.Forms.AnchorStyles.Right), System.Windows.Forms.AnchorStyles)
        Me.btnCloseSelected.Enabled = False
        Me.btnCloseSelected.Font = New System.Drawing.Font("Segoe UI", 9.5!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.btnCloseSelected.Location = New System.Drawing.Point(3, 3)
        Me.btnCloseSelected.Margin = New System.Windows.Forms.Padding(3, 3, 4, 3)
        Me.btnCloseSelected.MinimumSize = New System.Drawing.Size(120, 36)
        Me.btnCloseSelected.Name = "btnCloseSelected"
        Me.btnCloseSelected.Size = New System.Drawing.Size(130, 43)
        Me.btnCloseSelected.TabIndex = 0
        Me.btnCloseSelected.Text = "AUSGEWÄHLTE"
        Me.btnCloseSelected.UseVisualStyleBackColor = True
        '
        'btnCloseAll
        '
        Me.btnCloseAll.Anchor = CType((System.Windows.Forms.AnchorStyles.Top Or System.Windows.Forms.AnchorStyles.Bottom Or System.Windows.Forms.AnchorStyles.Right), System.Windows.Forms.AnchorStyles)
        Me.btnCloseAll.Enabled = False
        Me.btnCloseAll.Font = New System.Drawing.Font("Segoe UI", 9.5!, System.Drawing.FontStyle.Bold, System.Drawing.GraphicsUnit.Point, CType(0, Byte))
        Me.btnCloseAll.Location = New System.Drawing.Point(140, 3)
        Me.btnCloseAll.Margin = New System.Windows.Forms.Padding(4, 3, 3, 3)
        Me.btnCloseAll.MinimumSize = New System.Drawing.Size(120, 36)
        Me.btnCloseAll.Name = "btnCloseAll"
        Me.btnCloseAll.Size = New System.Drawing.Size(129, 43)
        Me.btnCloseAll.TabIndex = 1
        Me.btnCloseAll.Text = "ALLES SCHLIESSEN"
        Me.btnCloseAll.UseVisualStyleBackColor = True
        '
        'MainForm
        '
        Me.AutoScaleDimensions = New System.Drawing.SizeF(7.0!, 15.0!)
        Me.AutoScaleMode = System.Windows.Forms.AutoScaleMode.Font
        Me.ClientSize = New System.Drawing.Size(884, 527)
        Me.Controls.Add(Me.splitContainer)
        Me.Controls.Add(Me.tlpBottom)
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
        Me.tlpClosable.ResumeLayout(False)
        Me.tlpProtected.ResumeLayout(False)
        CType(Me.numMinMB, System.ComponentModel.ISupportInitialize).EndInit()
        Me.panelTop.ResumeLayout(False)
        Me.panelTop.PerformLayout()
        Me.tlpBottom.ResumeLayout(False)
        Me.tlpBottom.PerformLayout()
        Me.pnlBadges.ResumeLayout(False)
        Me.pnlBadges.PerformLayout()
        Me.tlpButtons.ResumeLayout(False)
        Me.ResumeLayout(False)

    End Sub

    Friend WithEvents splitContainer As System.Windows.Forms.SplitContainer
    Friend WithEvents tlpClosable As System.Windows.Forms.TableLayoutPanel
    Friend WithEvents lblClosableHeader As System.Windows.Forms.Label
    Friend WithEvents lvClosable As System.Windows.Forms.ListView
    Friend WithEvents chClosablePid As System.Windows.Forms.ColumnHeader
    Friend WithEvents chClosableName As System.Windows.Forms.ColumnHeader
    Friend WithEvents chClosableVRAM As System.Windows.Forms.ColumnHeader
    Friend WithEvents chClosableWindow As System.Windows.Forms.ColumnHeader
    Friend WithEvents tlpProtected As System.Windows.Forms.TableLayoutPanel
    Friend WithEvents lblProtectedHeader As System.Windows.Forms.Label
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
    Friend WithEvents tlpBottom As System.Windows.Forms.TableLayoutPanel
    Friend WithEvents pnlBadges As System.Windows.Forms.FlowLayoutPanel
    Friend WithEvents lblBadgeClosable As System.Windows.Forms.Label
    Friend WithEvents lblBadgeProtected As System.Windows.Forms.Label
    Friend WithEvents lblStatus As System.Windows.Forms.Label
    Friend WithEvents tlpButtons As System.Windows.Forms.TableLayoutPanel
    Friend WithEvents btnCloseSelected As System.Windows.Forms.Button
    Friend WithEvents btnCloseAll As System.Windows.Forms.Button

End Class
End Namespace