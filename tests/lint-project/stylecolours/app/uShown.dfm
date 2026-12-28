object ShownForm: TShownForm
  ClientHeight = 500
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object OkListCombo: TComboBox
    Left = 208
    Top = 8
    Width = 120
    Height = 21
    Style = csDropDownList
    Color = clYellow
  end
  object HitCombo: TComboBox
    Left = 208
    Top = 38
    Width = 120
    Height = 21
    Color = clYellow
  end
  object OkThemedCells: TStringGrid
    Left = 208
    Top = 68
    Width = 120
    Height = 21
    Color = clYellow
  end
  object HitCells: TStringGrid
    Left = 208
    Top = 98
    Width = 120
    Height = 21
    Color = clYellow
    DrawingStyle = gdsClassic
  end
  object HitChecks: TPanel
    Left = 208
    Top = 128
    Width = 120
    Height = 21
    Color = clCream
    Font.Color = clBlack
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentBackground = False
    ParentFont = False
    object InsideCheck: TCheckBox
      Left = 8
      Top = 2
      Width = 90
      Height = 17
      Caption = 'Paid'
    end
  end
end
