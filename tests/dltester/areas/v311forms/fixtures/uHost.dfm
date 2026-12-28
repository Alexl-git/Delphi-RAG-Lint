object Host: THost
  Left = 0
  Top = 0
  ClientHeight = 600
  ClientWidth = 900
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  TextHeight = 13
  inline FrSame: TFr
    Left = 0
    Top = 0
    Width = 320
    Height = 240
    TabOrder = 0
  end
  inline FrBig: TFr
    Left = 330
    Top = 0
    Width = 420
    Height = 340
    TabOrder = 1
  end
  inline FrSmall: TFr
    Left = 0
    Top = 250
    Width = 200
    Height = 100
    TabOrder = 2
  end
  inline FrOwn: TFr
    Left = 330
    Top = 350
    Width = 420
    Height = 240
    TabOrder = 3
    inherited B: TButton
      Left = 5
    end
  end
end