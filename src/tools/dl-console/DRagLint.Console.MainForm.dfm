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
  Font.Style = []
  Position = poScreenCenter
  KeyPreview = True
  Menu = mnuMain
  OnCreate = FormCreate
  OnShortCut = FormShortCut
  OnDestroy = FormDestroy
  TextHeight = 15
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
  object pcMain: TPageControl
    Left = 0
    Top = 150
    Width = 1064
    Height = 508
    ActivePage = tsCommands
    Align = alClient
    TabOrder = 2
    OnChange = pcMainChange
    object tsCommands: TTabSheet
      Caption = 'Commands'
      object splCommands: TSplitter
        Left = 340
        Top = 0
        Width = 5
        Height = 506
      end
      inline CommandList: TDLCommandList
        Left = 0
        Top = 0
        Width = 340
        Height = 506
        Align = alLeft
        TabOrder = 0
      end
      object pnlWork: TPanel
        Left = 345
        Top = 0
        Width = 711
        Height = 506
        Align = alClient
        BevelOuter = bvNone
        TabOrder = 1
        object splParams: TSplitter
          Left = 0
          Top = 270
          Width = 711
          Height = 5
          Cursor = crVSplit
          Align = alTop
        end
        inline ParamForm: TDLParamForm
          Left = 0
          Top = 0
          Width = 711
          Height = 270
          Align = alTop
          TabOrder = 0
        end
        inline RunPanel: TDLRunPanel
          Left = 0
          Top = 275
          Width = 711
          Height = 231
          Align = alClient
          TabOrder = 1
        end
      end
    end
    object tsFile: TTabSheet
      Caption = 'Current file'
      ImageIndex = 4
    end
    object tsCharts: TTabSheet
      Caption = 'Charts'
      ImageIndex = 1
    end
    object tsSettings: TTabSheet
      Caption = 'Settings'
      ImageIndex = 2
    end
    object tsMcp: TTabSheet
      Caption = 'MCP tools'
      ImageIndex = 3
    end
    object tsRules: TTabSheet
      Caption = 'Own rules'
      ImageIndex = 5
    end
    object tsFormCheck: TTabSheet
      ImageIndex = 6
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
      object mniSettings: TMenuItem
        Caption = '&Settings...'
        OnClick = mniSettingsClick
      end
    end
    object mniSource: TMenuItem
      Caption = 'So&urce'
      object mniFormatMethod: TMenuItem
        Caption = '&Format this method'
        ShortCut = 16452
        OnClick = mniFormatMethodClick
      end
      object mniUndoFormat: TMenuItem
        Caption = '&Undo the last format'
        OnClick = mniUndoFormatClick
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
