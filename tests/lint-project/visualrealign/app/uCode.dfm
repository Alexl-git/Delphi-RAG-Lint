object CodeForm: TCodeForm
  Left = 0
  Top = 0
  Caption = 'CodeForm form'
  ClientHeight = 120
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object HitCode: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Customer number of the last order'
  end
  object EdCode: TEdit
    Left = 72
    Top = 6
    Width = 100
    Height = 21
    TabOrder = 0
  end
  object PanelFree: TPanel
    Left = 0
    Top = 40
    Width = 400
    Height = 30
    TabOrder = 1
    object HitPanel: TLabel
      Left = 8
      Top = 8
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
  end
  object PanelMade: TPanel
    Left = 0
    Top = 74
    Width = 400
    Height = 30
    TabOrder = 1
    object HitMade: TLabel
      Left = 8
      Top = 8
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
  end
end
