object EscKey: TEscKey
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  BorderStyle = bsDialog
  KeyPreview = True
  OnKeyPress = FormKeyPress
  object OkClose: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Close'
    Default = True
    ModalResult = 2
  end
end
