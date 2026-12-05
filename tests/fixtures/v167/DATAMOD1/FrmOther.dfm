object frmOther: TfrmOther
  Caption = 'Other'
  object qryCust: TFDQuery
    SQL.Strings = (
      'SELECT 1 FROM RDB$DATABASE')
    Left = 40
    Top = 16
  end
  object dsLocal: TDataSource
    DataSet = qryCust
    Left = 120
    Top = 16
  end
end
