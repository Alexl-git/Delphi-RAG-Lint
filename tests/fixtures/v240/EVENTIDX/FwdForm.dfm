object FwdForm: TFwdForm
  Left = 0
  Top = 0
  Caption = 'FwdForm'
  ClientHeight = 120
  ClientWidth = 240
  OnCreate = FormCreate
  object Btn1: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Btn1'
    TabOrder = 0
    OnClick = Btn1Click
  end
  object Tmr: TTimer
    Left = 96
    Top = 8
  end
end
