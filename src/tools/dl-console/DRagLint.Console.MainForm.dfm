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
  KeyPreview = True
  Menu = mnuMain
  OnCreate = FormCreate
  OnShortCut = FormShortCut
  OnDestroy = FormDestroy
  TextHeight = 15
  object splCommands: TSplitter
    Left = 340
    Top = 150
    Width = 5
    Height = 508
  end
  inline ProjectBar: TDLProjectBar
    Left = 0
    Top = 0
    Width = 1064
    Height = 122
    Align = alTop
    TabOrder = 0
  end
  inline SearchBox: TDLSearchBox
    Left = 0
    Top = 122
    Width = 1064
    Height = 28
    Align = alTop
    TabOrder = 1
  end
  inline CommandList: TDLCommandList
    Left = 0
    Top = 150
    Width = 340
    Height = 508
    Align = alLeft
    TabOrder = 2
  end
  object pnlWork: TPanel
    Left = 345
    Top = 150
    Width = 719
    Height = 508
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 3
    object splParams: TSplitter
      Left = 0
      Top = 270
      Width = 719
      Height = 5
      Cursor = crVSplit
      Align = alTop
    end
    inline ParamForm: TDLParamForm
      Left = 0
      Top = 0
      Width = 719
      Height = 270
      Align = alTop
      TabOrder = 0
    end
    inline RunPanel: TDLRunPanel
      Left = 0
      Top = 275
      Width = 719
      Height = 291
      Align = alClient
      TabOrder = 1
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
    TabOrder = 4
  end
  object mnuMain: TMainMenu
    Left = 520
    Top = 480
    object mniOptions: TMenuItem
      Caption = '&Options'
      object mniAskBeforeWrites: TMenuItem
        AutoCheck = True
        Caption = '&Ask before a command that changes files'
        Checked = True
        OnClick = mniAskBeforeWritesClick
      end
    end
  end
  object tmrPoll: TTimer
    Interval = 100
    OnTimer = tmrPollTimer
    Left = 448
    Top = 480
  end
end