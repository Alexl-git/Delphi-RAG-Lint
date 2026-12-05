object FrmB: TFrmB
  Caption = 'FrmB'
  ClientHeight = 200
  ClientWidth = 300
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
