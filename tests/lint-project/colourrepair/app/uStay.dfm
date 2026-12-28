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
  object StayPaper: TPanel
    Left = 8
    Top = 260
    Width = 121
    Height = 21
    Color = clWhite
  end
  object StayChosen: TPanel
    Left = 8
    Top = 290
    Width = 121
    Height = 21
    Caption = 'Colour'
    Color = clWhite
  end
  object FixRedTest: TEdit
    Left = 8
    Top = 320
    Width = 121
    Height = 21
    Color = clWhite
  end
  object StayLogo: TPanel
    Left = 8
    Top = 350
    Width = 200
    Height = 40
    Caption = 'Welcome'
    Color = clWhite
    object Logo: TImage
      Left = 0
      Top = 0
      Width = 40
      Height = 40
    end
  end
  object StayRed: TLabel
    Left = 8
    Top = 400
    Width = 60
    Height = 13
    Caption = 'Red'
    Color = clRed
    Font.Color = clBlack
    ParentColor = False
    ParentFont = False
  end
end
