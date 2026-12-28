object StayForm: TStayForm
  ClientHeight = 600
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object StayYellow: TEdit
    Left = 8
    Top = 128
    Width = 121
    Height = 21
    Color = clYellow
    Font.Color = clBlack
    ParentFont = False
  end
  object StaySilver: TEdit
    Left = 8
    Top = 158
    Width = 121
    Height = 21
    Color = clSilver
  end
  object StayErrorEdit: TEdit
    Left = 8
    Top = 188
    Width = 121
    Height = 21
    Color = clWhite
  end
  object StayDrawn: TListBox
    Left = 8
    Top = 218
    Width = 121
    Height = 21
    Color = clWhite
    OnDrawItem = StayDrawnDrawItem
  end
  object StayLine: TPanel
    Left = 8
    Top = 248
    Width = 121
    Height = 2
    Color = clWhite
  end
end
