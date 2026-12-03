object frmMainN: TfrmMainN
  Left = 0
  Top = 0
  Caption = 'Main'
  ClientHeight = 300
  ClientWidth = 400
  Menu = MainMenu1
  object TrackBar1: TTrackBar
    Left = 8
    Top = 8
    Width = 150
    Height = 45
    OnChange = TrackBar1Change
  end
  object btnByName: TButton
    Left = 8
    Top = 60
    Width = 75
    Height = 25
    Caption = 'By name'
    OnClick = btnByNameClick
  end
  object btnContainer: TButton
    Left = 8
    Top = 90
    Width = 75
    Height = 25
    Caption = 'Container'
    OnClick = btnContainerClick
  end
  object MainMenu1: TMainMenu
    object mnuChild: TMenuItem
      Caption = 'Child'
      OnClick = mnuChildClick
    end
  end
  object Timer1: TTimer
    OnTimer = Timer1Timer
  end
end
