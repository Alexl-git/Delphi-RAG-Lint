object EscHidden: TEscHidden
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
  object HitHidden: TButton
    Left = 90
    Top = 8
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    Visible = False
  end
end
