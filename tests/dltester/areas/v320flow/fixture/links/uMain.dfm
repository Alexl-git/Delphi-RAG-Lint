object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'Main'
  ClientHeight = 200
  ClientWidth = 300
  OnCreate = FormCreate
  OnShow = FormShow
  object btnGo: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Go'
    OnClick = btnGoClick
  end
  object pbView: TPaintBox
    Left = 8
    Top = 40
    Width = 75
    Height = 75
    OnPaint = pbViewPaint
  end
  object tmrAuto: TTimer
    Interval = 500
    OnTimer = tmrAutoTimer
  end
  object tmrHeld: TTimer
    OnTimer = tmrHeldTimer
  end
  object tmrOff: TTimer
    Enabled = False
    OnTimer = tmrOffTimer
  end
end
