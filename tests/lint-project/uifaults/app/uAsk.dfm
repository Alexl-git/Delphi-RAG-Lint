object AskForm: TAskForm
  Left = 100
  Top = 100
  BorderStyle = bsDialog
  Caption = 'Ask'
  Position = poScreenCenter
  ClientHeight = 300
  ClientWidth = 400
  PixelsPerInch = 96
  TextHeight = 13
  object NameEdit: TEdit
    Left = 10
    Top = 10
    Width = 75
    Height = 21
    TabOrder = 0
  end
  object OkButton: TButton
    Left = 10
    Top = 50
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object CancelButton: TButton
    Left = 90
    Top = 50
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
