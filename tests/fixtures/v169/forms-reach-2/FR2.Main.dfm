object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'Forms Reach 2'
  ClientHeight = 260
  ClientWidth = 300
  OnCreate = FormCreate
  object btnSole: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Open Sole'
    TabOrder = 0
    OnClick = btnSoleClick
  end
  object btnMulti: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'Open Multi'
    TabOrder = 1
    OnClick = btnMultiClick
  end
  object btnAbs: TButton
    Left = 8
    Top = 72
    Width = 75
    Height = 25
    Caption = 'Open Abs'
    TabOrder = 2
    OnClick = btnAbsClick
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
  object btnVar: TButton
    Left = 8
    Top = 136
    Width = 75
    Height = 25
    Caption = 'Open Var'
    TabOrder = 4
    OnClick = btnVarClick
  end
  object btnCond: TButton
    Left = 8
    Top = 168
    Width = 75
    Height = 25
    Caption = 'Open Cond'
    TabOrder = 5
    OnClick = btnCondClick
  end
  object btnField: TButton
    Left = 8
    Top = 200
    Width = 75
    Height = 25
    Caption = 'Open Field'
    TabOrder = 6
    OnClick = btnFieldClick
  end
end
