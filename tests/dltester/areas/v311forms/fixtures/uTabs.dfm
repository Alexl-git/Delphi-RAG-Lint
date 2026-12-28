object Tabs: TTabs
  Left = 0
  Top = 0
  ClientHeight = 240
  ClientWidth = 320
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  TextHeight = 13
  object PC: TPageControl
    Left = 0
    Top = 0
    Width = 320
    Height = 240
    ActivePage = S1
    Align = alClient
    TabOrder = 0
    object S1: TTabSheet
      Caption = 'S1'
      DesignSize = (
        312
        212)
      object B1: TButton
        Left = 200
        Top = 100
        Width = 80
        Height = 25
        Anchors = [akTop, akRight]
        TabOrder = 0
      end
      object P1: TPanel
        Left = 0
        Top = 180
        Width = 312
        Height = 32
        Align = alBottom
        TabOrder = 1
      end
    end
    object S2: TTabSheet
      Caption = 'S2'
      object B2: TButton
        Left = 200
        Top = 100
        Width = 80
        Height = 25
        Anchors = [akTop, akRight]
        TabOrder = 0
      end
    end
  end
end
