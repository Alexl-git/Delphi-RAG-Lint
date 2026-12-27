object CleanForm: TCleanForm
  Left = 0
  Top = 0
  Caption = 'Clean form'
  Height = 139
  Width = 216
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object OkTitle: TLabel
    Left = 8
    Top = 8
    Width = 160
    Height = 13
    AutoSize = False
    Caption = 'Order <1> & more'
    ShowAccelChar = False
  end
  object OkPages: TPageControl
    Left = 8
    Top = 30
    Width = 180
    Height = 60
    ActivePage = OkOne
    TabOrder = 0
    object OkOne: TTabSheet
      Caption = 'One'
    end
    object OkTwo: TTabSheet
      Caption = 'Two'
    end
  end
end
