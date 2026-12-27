object CatForm: TCatForm
  Left = 0
  Top = 0
  Caption = 'Category'
  ClientHeight = 200
  ClientWidth = 400
  TextHeight = 15
  object NameLabel: TLabel
    Left = 8
    Top = 12
    Width = 32
    Height = 15
    Caption = '&Name'
  end
  object NameEdit: TEdit
    Left = 100
    Top = 8
    Width = 121
    Height = 23
    TabOrder = 0
  end
  object CityEdit: TEdit
    Left = 100
    Top = 72
    Width = 121
    Height = 23
    TabOrder = 1
  end
  object StreetEdit: TEdit
    Left = 100
    Top = 40
    Width = 121
    Height = 23
    TabOrder = 2
  end
  object TwinEdit: TEdit
    Left = 100
    Top = 104
    Width = 121
    Height = 23
    TabOrder = 2
  end
end
