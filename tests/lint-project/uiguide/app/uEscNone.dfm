object EscNone: TEscNone
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  BorderStyle = bsDialog
  object OkOk: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
  object HitCancel: TButton
    Left = 90
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Cancel'
    ModalResult = 2
  end
end
