object FrmA: TFrmA
  Caption = 'FrmA'
  ClientHeight = 200
  ClientWidth = 300
  object conMain: TFDConnection
    LoginPrompt = False
    Left = 120
    Top = 8
  end
  object dsShared: TDataSource
    DataSet = dmSmall.qryShared
    Left = 16
    Top = 8
  end
  object dsPair: TDataSource
    DataSet = dmSmall.qryPair
    Left = 16
    Top = 16
  end
end
