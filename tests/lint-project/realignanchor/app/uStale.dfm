object StaleForm: TStaleForm
  Left = 0
  Top = 0
  Caption = 'StaleForm'
  ClientHeight = 120
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object S1: TPanel
    Left = 8
    Top = 8
    Width = 600
    Height = 30
    BevelOuter = bvNone
    object HitStale: TcxLabel
      Left = 8
      Top = 6
      Width = 30
      Height = 17
      Caption = 'Customer number'
      Properties.Alignment.Horz = taRightJustify
      AnchorX = 330
    end
    object EdStale: TEdit
      Left = 300
      Top = 4
      Width = 60
      Height = 21
    end
  end
  object S2: TPanel
    Left = 14
    Top = 60
    Width = 580
    Height = 30
    BevelOuter = bvNone
    object GoodStale: TcxLabel
      Left = 260
      Top = 6
      Width = 30
      Height = 17
      Caption = 'Customer number'
      Properties.Alignment.Horz = taRightJustify
      AnchorX = 120
    end
    object EdGood: TEdit
      Left = 300
      Top = 4
      Width = 60
      Height = 21
    end
  end
end
