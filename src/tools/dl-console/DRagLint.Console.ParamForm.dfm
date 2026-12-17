object DLParamForm: TDLParamForm
  Left = 0
  Top = 0
  Width = 719
  Height = 270
  Align = alTop
  TabOrder = 0
  object memHelp: TMemo
    Left = 0
    Top = 0
    Width = 719
    Height = 90
    Align = alTop
    Color = clBtnFace
    ReadOnly = True
    ScrollBars = ssVertical
    TabOrder = 0
  end
  object btnHelp: TButton
    Left = 685
    Top = 2
    Width = 28
    Height = 25
    Hint = 'Open the help page of this command'
    Anchors = [akTop, akRight]
    Caption = '?'
    Enabled = False
    ParentShowHint = False
    ShowHint = True
    TabOrder = 2
    OnClick = btnHelpClick
  end
  object sbxParams: TScrollBox
    Left = 0
    Top = 90
    Width = 719
    Height = 180
    VertScrollBar.Tracking = True
    Align = alClient
    TabOrder = 1
  end
end
