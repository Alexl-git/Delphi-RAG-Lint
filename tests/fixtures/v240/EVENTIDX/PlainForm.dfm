object PlainForm: TPlainForm
  Left = 0
  Top = 0
  Caption = 'PlainForm'
  ClientHeight = 120
  ClientWidth = 240
  object Btn2: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Btn2'
    TabOrder = 0
    OnClick = Btn2Click
  end
  object Pinger1: TPinger
    OnPing = Pinger1Ping
    Left = 96
    Top = 8
  end
end
