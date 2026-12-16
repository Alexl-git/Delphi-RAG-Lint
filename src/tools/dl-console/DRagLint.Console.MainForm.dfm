object DLConsoleForm: TDLConsoleForm
  Left = 0
  Top = 0
  Caption = 'DL Console'
  ClientHeight = 681
  ClientWidth = 1064
  Color = clBtnFace
  Constraints.MinHeight = 480
  Constraints.MinWidth = 760
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object splCommands: TSplitter
    Left = 340
    Top = 92
    Width = 5
    Height = 566
  end
  object pnlProject: TPanel
    Left = 0
    Top = 0
    Width = 1064
    Height = 92
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      1064
      92)
    object lblProject: TLabel
      Left = 8
      Top = 11
      Width = 37
      Height = 15
      Caption = '&Project'
      FocusControl = edtProject
    end
    object lblDb: TLabel
      Left = 8
      Top = 40
      Width = 48
      Height = 15
      Caption = '&Database'
      FocusControl = edtDb
    end
    object edtProject: TEdit
      Left = 76
      Top = 8
      Width = 800
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 0
      TextHint = 'a .dproj, .dpr or .dpk file'
      OnEnter = EditEnter
      OnExit = EditExit
    end
    object btnProject: TButton
      Left = 882
      Top = 7
      Width = 84
      Height = 25
      Anchors = [akTop, akRight]
      Caption = '&Browse...'
      TabOrder = 1
      OnClick = btnProjectClick
    end
    object btnOpen: TButton
      Left = 972
      Top = 7
      Width = 84
      Height = 25
      Anchors = [akTop, akRight]
      Caption = '&Open'
      TabOrder = 2
      OnClick = btnOpenClick
    end
    object edtDb: TEdit
      Left = 76
      Top = 37
      Width = 800
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 3
      TextHint = 'filled when a project is opened; or pick an index .sqlite file'
      OnChange = edtDbChange
    end
    object btnDb: TButton
      Left = 882
      Top = 36
      Width = 84
      Height = 25
      Anchors = [akTop, akRight]
      Caption = 'B&rowse...'
      TabOrder = 4
      OnClick = btnDbClick
    end
    object btnEngine: TButton
      Left = 972
      Top = 36
      Width = 84
      Height = 25
      Hint = 'Look for drag-lint.exe again and re-read its command list'
      Anchors = [akTop, akRight]
      Caption = 'R&eload engine'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 5
      OnClick = btnEngineClick
    end
    object lblEngine: TStaticText
      Left = 76
      Top = 67
      Width = 980
      Height = 19
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowAccelChar = False
      TabOrder = 6
    end
  end
  object pnlCommands: TPanel
    Left = 0
    Top = 92
    Width = 340
    Height = 566
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    DesignSize = (
      340
      566)
    object lblFilter: TLabel
      Left = 8
      Top = 7
      Width = 29
      Height = 15
      Caption = '&Find'
      FocusControl = edtFilter
    end
    object edtFilter: TEdit
      Left = 76
      Top = 4
      Width = 260
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 0
      TextHint = 'a verb, a flag or a word of the help'
      OnChange = edtFilterChange
    end
    object lstCommands: TListBox
      Left = 8
      Top = 33
      Width = 328
      Height = 529
      Anchors = [akLeft, akTop, akRight, akBottom]
      ItemHeight = 15
      TabOrder = 1
      OnClick = lstCommandsClick
    end
  end
  object pnlWork: TPanel
    Left = 345
    Top = 92
    Width = 719
    Height = 566
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object splParams: TSplitter
      Left = 0
      Top = 270
      Width = 719
      Height = 5
      Cursor = crVSplit
      Align = alTop
    end
    object memHelp: TMemo
      Left = 0
      Top = 0
      Width = 719
      Height = 90
      Align = alTop
      Color = clBtnFace
      ReadOnly = True
      ScrollBars = ssVertical
      TabOrder = 0
    end
    object sbxParams: TScrollBox
      Left = 0
      Top = 90
      Width = 719
      Height = 180
      VertScrollBar.Tracking = True
      Align = alTop
      TabOrder = 1
    end
    object pnlRun: TPanel
      Left = 0
      Top = 275
      Width = 719
      Height = 58
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 2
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
        Width = 521
        Height = 23
        Anchors = [akLeft, akTop, akRight]
        TabOrder = 0
        TextHint = 'drag-lint ask "<question>"'
        OnChange = edtCommandChange
        OnEnter = EditEnter
        OnExit = EditExit
      end
      object btnRun: TButton
        Left = 535
        Top = 23
        Width = 84
        Height = 25
        Anchors = [akTop, akRight]
        Caption = 'R&un'
        Enabled = False
        TabOrder = 1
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
        TabOrder = 2
        OnClick = btnCancelClick
      end
    end
    object memOutput: TMemo
      Left = 0
      Top = 333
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
      TabOrder = 3
      WordWrap = False
    end
  end
  object lblStatus: TStaticText
    Left = 0
    Top = 658
    Width = 1064
    Height = 23
    Align = alBottom
    AutoSize = False
    BorderStyle = sbsSunken
    ShowAccelChar = False
    TabOrder = 3
  end
  object tmrPoll: TTimer
    Interval = 100
    OnTimer = tmrPollTimer
    Left = 448
    Top = 480
  end
  object dlgOpen: TFileOpenDialog
    FavoriteLinks = <>
    FileTypes = <>
    Options = []
    Left = 528
    Top = 480
  end
end
