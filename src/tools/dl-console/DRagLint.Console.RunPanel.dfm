object DLRunPanel: TDLRunPanel
  Left = 0
  Top = 0
  Width = 719
  Height = 291
  Align = alClient
  TabOrder = 0
  object pnlRun: TPanel
    Left = 0
    Top = 0
    Width = 719
    Height = 104
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      719
      104)
    object lblCommand: TLabel
      Left = 8
      Top = 3
      Width = 250
      Height = 15
      Caption = '&Command line (run exactly as shown; you can type here)'
      FocusControl = edtCommand
    end
    object edtCommand: TEdit
      Left = 8
      Top = 24
      Width = 427
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 0
      TextHint = 'drag-lint ask "<question>"'
      OnChange = edtCommandChange
      OnEnter = EditEnter
      OnExit = EditExit
    end
    object btnCopy: TButton
      Left = 441
      Top = 23
      Width = 84
      Height = 25
      Hint = 'Copy the command line to the clipboard'
      Anchors = [akTop, akRight]
      Caption = 'Cop&y'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 1
      OnClick = btnCopyClick
    end
    object btnRun: TButton
      Left = 535
      Top = 23
      Width = 84
      Height = 25
      Anchors = [akTop, akRight]
      Caption = 'R&un'
      Enabled = False
      TabOrder = 2
      OnClick = btnRunClick
    end
    object btnCancel: TButton
      Left = 627
      Top = 23
      Width = 84
      Height = 25
      Anchors = [akTop, akRight]
      Caption = 'Cance&l'
      Enabled = False
      TabOrder = 3
      OnClick = btnCancelClick
    end
    object lblHistory: TLabel
      Left = 8
      Top = 54
      Width = 200
      Height = 15
      Caption = '&History (earlier commands of this project)'
      FocusControl = cboHistory
    end
    object cboHistory: TComboBox
      Left = 8
      Top = 72
      Width = 427
      Height = 23
      Style = csDropDownList
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 4
      OnChange = cboHistoryChange
    end
    object btnSave: TButton
      Left = 441
      Top = 71
      Width = 120
      Height = 25
      Hint = 'Save the output shown below as a text file'
      Anchors = [akTop, akRight]
      Caption = 'Sa&ve output...'
      Enabled = False
      ParentShowHint = False
      ShowHint = True
      TabOrder = 5
      OnClick = btnSaveClick
    end
    object btnView: TButton
      Left = 567
      Top = 71
      Width = 144
      Height = 25
      Hint = 'Switch the answer between the list of rows and the plain text'
      Anchors = [akTop, akRight]
      Caption = 'Show &text'
      Enabled = False
      ParentShowHint = False
      ShowHint = True
      TabOrder = 6
      OnClick = btnViewClick
    end
  end
  object lvResults: TListView
    Left = 0
    Top = 104
    Width = 719
    Height = 187
    Align = alClient
    Columns = <>
    GridLines = True
    OwnerData = True
    ReadOnly = True
    RowSelect = True
    TabOrder = 2
    ViewStyle = vsReport
    Visible = False
    OnData = lvResultsData
    OnDblClick = lvResultsDblClick
    OnKeyDown = lvResultsKeyDown
  end
  object memOutput: TMemo
    Left = 0
    Top = 104
    Width = 719
    Height = 187
    Align = alClient
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Consolas'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    ScrollBars = ssBoth
    TabOrder = 1
    WordWrap = False
  end
  object tmrPoll: TTimer
    Interval = 100
    OnTimer = tmrPollTimer
    Left = 448
    Top = 160
  end
end
