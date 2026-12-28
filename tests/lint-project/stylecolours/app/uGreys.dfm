object GreyForm: TGreyForm
  ClientHeight = 500
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitWhite: TEdit
    Left = 8
    Top = 8
    Width = 120
    Height = 21
    Color = clWhite
    Font.Color = clBlack
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object HitBlack: TLabel
    Left = 8
    Top = 38
    Width = 120
    Height = 21
    Caption = 'Customer'
    Font.Color = clBlack
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object ErrorLabel: TLabel
    Left = 8
    Top = 68
    Width = 120
    Height = 21
    Caption = 'Customer'
    Font.Color = clBlack
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkNote: TEdit
    Left = 8
    Top = 98
    Width = 120
    Height = 21
    Color = clYellow
    Font.Color = clBlack
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkLine: TPanel
    Left = 8
    Top = 200
    Width = 200
    Height = 1
    Color = clSilver
  end
  object OkRedLabel: TLabel
    Left = 8
    Top = 128
    Width = 120
    Height = 21
    Caption = 'Customer'
    Font.Color = clRed
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkWhiteList: TComboBox
    Left = 208
    Top = 8
    Width = 120
    Height = 21
    Style = csDropDownList
    Color = clWhite
  end
end
