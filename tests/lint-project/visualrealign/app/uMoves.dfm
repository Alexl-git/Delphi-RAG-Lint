object MovesForm: TMovesForm
  Left = 0
  Top = 0
  Caption = 'MovesForm form'
  ClientHeight = 520
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object HitFree: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Customer number of the last order'
  end
  object BoxShift: TGroupBox
    Left = 8
    Top = 30
    Width = 600
    Height = 40
    Caption = 'Shift'
    TabOrder = 0
    object HitShift: TLabel
      Left = 8
      Top = 16
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object EdShift: TEdit
      Left = 72
      Top = 14
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object BtnShift: TButton
      Left = 180
      Top = 12
      Width = 75
      Height = 25
      Caption = 'Find'
      TabOrder = 1
    end
  end
  object BoxColumn: TGroupBox
    Left = 8
    Top = 76
    Width = 600
    Height = 90
    Caption = 'Column'
    TabOrder = 1
    object LabFits: TLabel
      Left = 8
      Top = 16
      Width = 100
      Height = 13
      AutoSize = False
      Caption = 'Name'
    end
    object HitColumn: TLabel
      Left = 8
      Top = 40
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object EdColA: TEdit
      Left = 112
      Top = 14
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object EdColB: TEdit
      Left = 112
      Top = 38
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object EdColC: TEdit
      Left = 113
      Top = 62
      Width = 100
      Height = 21
      TabOrder = 0
    end
  end
  object PanelFrame: TPanel
    Left = 8
    Top = 172
    Width = 600
    Height = 48
    BevelOuter = bvNone
    TabOrder = 2
    object BoxFrame: TGroupBox
      Left = 0
      Top = 2
      Width = 200
      Height = 40
      Caption = 'Frame'
      TabOrder = 0
      object HitFrame: TLabel
        Left = 8
        Top = 16
        Width = 60
        Height = 13
        AutoSize = False
        Caption = 'Customer number of the last order'
      end
      object EdFrame: TEdit
        Left = 72
        Top = 14
        Width = 120
        Height = 21
        TabOrder = 0
      end
    end
    object BoxRight: TGroupBox
      Left = 208
      Top = 2
      Width = 100
      Height = 40
      Caption = 'Right'
      TabOrder = 1
    end
  end
  object BoxUnder: TGroupBox
    Left = 8
    Top = 226
    Width = 600
    Height = 40
    Caption = 'Under'
    TabOrder = 3
    object HitUnder: TLabel
      Left = 8
      Top = 16
      Width = 160
      Height = 13
      Caption = 'Customer number of the last order'
    end
    object EdUnder: TEdit
      Left = 120
      Top = 14
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object HitAuto: TLabel
      Left = 300
      Top = 16
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object EdAuto: TEdit
      Left = 364
      Top = 14
      Width = 60
      TabOrder = 1
    end
  end
  object BoxDown: TGroupBox
    Left = 8
    Top = 272
    Width = 600
    Height = 90
    Caption = 'Down'
    TabOrder = 4
    object HitDown: TLabel
      Left = 8
      Top = 16
      Width = 80
      Height = 26
      AutoSize = False
      Caption = 'Customer number of the last order'
      WordWrap = True
    end
    object EdDown: TEdit
      Left = 8
      Top = 46
      Width = 100
      Height = 21
      TabOrder = 0
    end
  end
  object HitRight: TLabel
    Left = 300
    Top = 370
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Customer number of the last order'
    Alignment = taRightJustify
  end
  object HitCentre: TLabel
    Left = 300
    Top = 390
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Customer number of the last order'
    Alignment = taCenter
  end
  object HitButton: TButton
    Left = 8
    Top = 410
    Width = 60
    Height = 25
    Caption = 'Customer number of the last order'
    TabOrder = 5
  end
  object HitRows: TLabel
    Left = 8
    Top = 442
    Width = 240
    Height = 7
    AutoSize = False
    Caption = 'Customer number of the last order'
  end
  object PanelBottom: TPanel
    Left = 0
    Top = 480
    Width = 640
    Height = 40
    Align = alBottom
    TabOrder = 6
  end
end
