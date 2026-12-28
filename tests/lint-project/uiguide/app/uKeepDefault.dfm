object KeepDefault: TKeepDefault
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  object OkDelete: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete'
  end
  object OkKeep: TButton
    Left = 90
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Keep'
    Default = True
  end
end
