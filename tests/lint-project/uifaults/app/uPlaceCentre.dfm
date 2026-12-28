object OkCentre: TCentreForm
  Left = 2400
  Top = 100
  BorderStyle = bsDialog
  Caption = 'Dialog'
  Position = poScreenCenter
  ClientHeight = 300
  ClientWidth = 400
  PixelsPerInch = 96
  TextHeight = 13
  object OkAbout: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'OK'
    Default = True
    ModalResult = 2
  end
end
