object ClickForm: TClickForm
  Left = 0
  Top = 0
  Caption = 'ClickForm'
  ClientHeight = 120
  ClientWidth = 240
  object Clicker1: TFwdClicker
    OnClick = Clicker1Click
    Left = 8
    Top = 8
  end
  object Caller1: TFwdCaller
    OnFire = Caller1Fire
    Left = 48
    Top = 8
  end
  object Btn3: TButton
    Left = 96
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Btn3'
    TabOrder = 0
    OnClick = Btn3Click
  end
end
