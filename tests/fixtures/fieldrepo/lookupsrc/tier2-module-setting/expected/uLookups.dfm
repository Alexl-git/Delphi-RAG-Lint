object dmlSystemLookup: TdmlSystemLookup
  Height = 150
  Width = 215
  object FDConnection1: TFDConnection
    Params.Strings = (
      'DriverID=SQLite'
      'Database=:memory:')
    LoginPrompt = False
    Left = 24
    Top = 16
  end
  object tblLookupCUSTOMER: TFDTable
    Connection = FDConnection1
    UpdateOptions.ReadOnly = True
    TableName = 'CUSTOMER'
  end
end
