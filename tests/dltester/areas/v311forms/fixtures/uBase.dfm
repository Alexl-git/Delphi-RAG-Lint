object Base: TBase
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
  DesignSize = (
    320
    240)
  TextHeight = 13
  object B: TButton
    Left = 220
    Top = 200
    Width = 80
    Height = 25
    Anchors = [akRight, akBottom]
    TabOrder = 0
  end
  object C: TButton
    Left = 10
    Top = 60
    Width = 300
    Height = 25
    Anchors = [akLeft, akTop, akRight]
    TabOrder = 1
  end
  object P: TPanel
    Left = 0
    Top = 0
    Width = 320
    Height = 41
    Align = alTop
    TabOrder = 2
    object R: TButton
      Left = 230
      Top = 8
      Width = 80
      Height = 25
      Anchors = [akTop, akRight]
      TabOrder = 0
    end
  end
  object Q: TPanel
    Left = 0
    Top = 41
    Width = 320
    Height = 199
    Align = alClient
    TabOrder = 3
    object D: TButton
      Left = 0
      Top = 100
      Width = 50
      Height = 20
      Anchors = []
      TabOrder = 0
    end
  end
end