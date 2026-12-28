object Small: TSmall
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitTiny: TSpeedButton
    Left = 8
    Top = 8
    Width = 12
    Height = 12
    Hint = 'Next'
  end
  object OkKey: TSpeedButton
    Left = 40
    Top = 8
    Width = 13
    Height = 61
    Hint = 'C sharp'
  end
  object OkUsual: TSpeedButton
    Left = 70
    Top = 8
    Width = 23
    Height = 22
    Hint = 'Last'
  end
  object HitFont: TLabel
    Left = 8
    Top = 100
    Width = 60
    Height = 11
    Caption = 'Terms'
    Font.Height = -8
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkFont: TLabel
    Left = 8
    Top = 130
    Width = 60
    Height = 13
    Caption = 'Price'
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
