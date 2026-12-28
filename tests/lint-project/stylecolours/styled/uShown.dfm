object ShownForm: TShownForm
  ClientHeight = 500
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitCombo: TComboBox
    Left = 208
    Top = 8
    Width = 120
    Height = 21
    Color = clCream
    StyleElements = [seFont, seBorder]
  end
  object LostCells: TStringGrid
    Left = 208
    Top = 38
    Width = 120
    Height = 21
    Color = clCream
    DrawingStyle = gdsClassic
    StyleElements = [seFont, seBorder]
  end
  object OkShownFont: TEdit
    Left = 208
    Top = 68
    Width = 120
    Height = 21
    Color = clCream
    Font.Color = clNavy
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
    StyleElements = [seFont, seBorder]
  end
end
