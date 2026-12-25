object frmShell: TfrmShell
  Left = 200
  Top = 108
  Width = 300
  Height = 200
  Caption = 'Shell'
  object btnRun: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Run'
    OnClick = btnRunClick
  end
  object actList: TActionList
    Left = 16
    Top = 48
    object actPrint: TAction
      Caption = 'Print'
      OnExecute = actPrintExecute
    end
  end
end
