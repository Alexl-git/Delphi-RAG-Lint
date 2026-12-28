object BaseForm: TBaseForm
  ClientHeight = 600
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object StayPanel: TPanel
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clWhite
    ParentBackground = False
  end
  object FixBase: TEdit
    Left = 8
    Top = 38
    Width = 121
    Height = 21
    Color = clWhite
  end
  object StayBase: TEdit
    Left = 8
    Top = 200
    Width = 121
    Height = 21
    Color = clWhite
  end
end
