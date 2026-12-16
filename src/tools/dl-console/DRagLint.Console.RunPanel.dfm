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
    Height = 58
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      719
      58)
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
  end
  object memOutput: TMemo
    Left = 0
    Top = 58
    Width = 719
    Height = 233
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
