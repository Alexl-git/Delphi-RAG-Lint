object TabStops: TTabStops
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  OnCreate = FormCreate
  object HitMouse: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    TabStop = False
  end
  object OkLetter: TButton
    Left = 90
    Top = 8
    Width = 75
    Height = 25
    Caption = '&Next'
    TabStop = False
  end
  object OkEnter: TButton
    Left = 172
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Find'
    Default = True
    TabStop = False
  end
  object OkRead: TEdit
    Left = 8
    Top = 60
    Width = 100
    Height = 21
    ReadOnly = True
    TabStop = False
  end
  object OkCode: TButton
    Left = 254
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Undo'
    TabStop = False
  end
end
