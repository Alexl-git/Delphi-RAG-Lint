object StyledForm: TStyledForm
  ClientHeight = 500
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitPanel: TPanel
    Left = 8
    Top = 8
    Width = 120
    Height = 21
    Caption = 'Customer'
    Color = clCream
    ParentBackground = False
    StyleElements = [seFont, seBorder]
  end
  object HitLabel: TLabel
    Left = 8
    Top = 38
    Width = 120
    Height = 21
    Caption = 'Customer'
    Color = clCream
    Transparent = False
  end
  object HitNoFont: TEdit
    Left = 8
    Top = 68
    Width = 120
    Height = 21
    StyleElements = [seClient, seBorder]
  end
  object OkMemo: TMemo
    Left = 8
    Top = 98
    Width = 120
    Height = 21
    Color = clCream
    StyleElements = [seFont, seBorder]
  end
  object OkNone: TPanel
    Left = 8
    Top = 128
    Width = 120
    Height = 21
    Color = clCream
    ParentBackground = False
    StyleElements = [seBorder]
  end
  object LostColour: TEdit
    Left = 8
    Top = 158
    Width = 120
    Height = 21
    Color = clYellow
  end
  object OkLine: TPanel
    Left = 8
    Top = 218
    Width = 120
    Height = 2
    Color = clCream
    ParentBackground = False
    StyleElements = [seFont, seBorder]
  end
  object OkNoText: TPanel
    Left = 8
    Top = 228
    Width = 120
    Height = 21
    Caption = 'Customer'
    Font.Color = clNavy
    ParentFont = False
    ShowCaption = False
  end
  object HitBox: TPanel
    Left = 8
    Top = 258
    Width = 160
    Height = 41
    Color = clCream
    ParentBackground = False
    StyleElements = [seFont, seBorder]
    object OnBox: TCheckBox
      Left = 8
      Top = 8
      Width = 97
      Height = 17
      Caption = 'Paid'
    end
  end
  object OkWhite: TEdit
    Left = 8
    Top = 188
    Width = 120
    Height = 21
    Color = clWhite
  end
end
