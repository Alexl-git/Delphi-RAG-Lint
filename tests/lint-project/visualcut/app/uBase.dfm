object BaseForm: TBaseForm
  Left = 0
  Top = 0
  Caption = 'BaseForm form'
  ClientHeight = 600
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object HitInBase: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Customer number of the last order'
  end
  object HitInHeir: TLabel
    Left = 8
    Top = 28
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Short'
  end
  object HitGrown: TLabel
    Left = 8
    Top = 68
    Width = 60
    Height = 25
    AutoSize = False
    Caption = 'Customer'
  end
end
