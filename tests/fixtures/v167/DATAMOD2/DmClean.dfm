object dmClean: TdmClean
  OldCreateOrder = False
  Height = 200
  Width = 200
  object qryClean: TFDQuery
    SQL.Strings = (
      'SELECT * FROM PARTS')
    Left = 16
    Top = 8
  end
  object dsClean: TDataSource
    DataSet = qryClean
    Left = 88
    Top = 8
  end
end
