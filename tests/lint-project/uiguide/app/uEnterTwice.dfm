object EnterTwice: TEnterTwice
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  object OkFirst: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Search'
    Default = True
  end
  object HitSecond: TButton
    Left = 90
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    Default = True
  end
  object OkThird: TButton
    Left = 180
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Stop'
    Default = True
    Visible = False
  end
end
