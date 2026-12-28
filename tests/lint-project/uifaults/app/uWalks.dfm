object WalksForm: TWalksForm
  Left = 100
  Top = 100
  BorderStyle = bsDialog
  Caption = 'Dialog'
  Position = poScreenCenter
  ClientHeight = 300
  ClientWidth = 400
  PixelsPerInch = 96
  TextHeight = 13
  object OkWalked: TButton
    Left = 10
    Top = 10
    Width = 75
    Height = 25
    Caption = 'Print'
    Enabled = False
    TabOrder = 0
    OnClick = WalkedClick
  end
end
