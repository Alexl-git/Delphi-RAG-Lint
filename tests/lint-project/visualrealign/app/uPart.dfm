object PartFrame: TPartFrame
  Left = 0
  Top = 0
  Width = 200
  Height = 40
  TabOrder = 0
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  ParentFont = False
  object HitPart: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Customer number of the last order'
  end
  object EdPart: TEdit
    Left = 72
    Top = 6
    Width = 120
    Height = 21
    TabOrder = 0
  end
end
