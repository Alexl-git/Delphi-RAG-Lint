object frmLinks: TfrmLinks
  Left = 200
  Top = 108
  Width = 300
  Height = 200
  Caption = 'Links'
  OnResize = FormResize
  object btnGo: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Go'
  end
  object memLog: TMemo
    Left = 8
    Top = 40
    Width = 75
    Height = 25
  end
  object tmrOff: TTimer
    Enabled = False
    Interval = 2000
    OnTimer = tmrOffTimer
    Left = 16
    Top = 16
  end
  object tmrOn: TTimer
    OnTimer = tmrOnTimer
    Left = 48
    Top = 16
  end
  object tmrNoHandler: TTimer
    Left = 80
    Top = 16
  end
end
