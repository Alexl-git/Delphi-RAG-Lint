object StyledForm: TStyledForm
  Left = 0
  Top = 0
  ClientHeight = 200
  ClientWidth = 300
  PixelsPerInch = 96
  TextHeight = 13
  object FarLabel: TcxLabel
    Left = 8
    Top = 8
    Caption = 'Far'
    Style.StyleController = StyleMod.BigStyle
  end
  object SecondFarLabel: TcxLabel
    Left = 8
    Top = 28
    Caption = 'Far too'
    Style.StyleController = StyleMod.BigStyle
  end
  object NearLabel: TcxLabel
    Left = 8
    Top = 48
    Caption = 'Near'
    Style.StyleController = OwnStyle
  end
  object LostLabel: TcxLabel
    Left = 8
    Top = 68
    Caption = 'Lost'
    Style.StyleController = StyleMod.NoStyle
  end
  object StrayLabel: TcxLabel
    Left = 8
    Top = 88
    Caption = 'Stray'
    Style.StyleController = NoMod.BigStyle
  end
  object TwinLabel: TcxLabel
    Left = 8
    Top = 108
    Caption = 'Twin'
    Style.StyleController = TwinMod.Any
  end
  object PlainLabel: TcxLabel
    Left = 8
    Top = 128
    Caption = 'Plain'
  end
  object OwnStyle: TcxEditStyleController
    Style.Font.Height = -13
    Left = 200
    Top = 8
  end
end
