object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'Forms Reach'
  ClientHeight = 200
  ClientWidth = 300
  object btnDirect: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Open Direct'
    TabOrder = 0
    OnClick = btnDirectClick
  end
  object btnReport: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'Open Report'
    TabOrder = 1
    OnClick = btnReportClick
  end
  object btnAuto: TButton
    Left = 8
    Top = 72
    Width = 75
    Height = 25
    Caption = 'Open Auto'
    TabOrder = 2
    OnClick = btnAutoClick
  end
  object btnMeta: TButton
    Left = 8
    Top = 104
    Width = 75
    Height = 25
    Caption = 'Open Meta'
    TabOrder = 3
    OnClick = btnMetaClick
  end
end