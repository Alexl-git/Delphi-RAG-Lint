object dmSmall: TdmSmall
  OldCreateOrder = False
  Height = 300
  Width = 400
  object conn: TFDConnection
    Params.Strings = (
      'Database=fixture')
    LoginPrompt = False
    Left = 16
    Top = 8
  end
  object qryUsed: TFDQuery
    Connection = conn
    UpdateObject = updUsed
    SQL.Strings = (
      'SELECT * FROM CUST')
    Left = 16
    Top = 56
  end
  object updUsed: TFDUpdateSQL
    Left = 88
    Top = 56
  end
  object qryUnused: TFDQuery
    Connection = conn
    SQL.Strings = (
      'SELECT * FROM OLDCUST')
    Left = 16
    Top = 104
  end
  object qryByString: TFDQuery
    Connection = conn
    Left = 16
    Top = 152
  end
  object qryWith: TFDQuery
    Connection = conn
    Left = 16
    Top = 200
  end
  object dsUnused: TDataSource
    DataSet = qryUsed
    Left = 160
    Top = 56
  end
  object qryShared: TFDQuery
    Connection = conn
    SQL.Strings = (
      'SELECT * FROM ORDERS')
    Left = 232
    Top = 8
  end
  object qryPair: TFDQuery
    Connection = conn
    Left = 232
    Top = 56
  end
  object qryChain: TFDQuery
    Connection = conn
    Left = 232
    Top = 104
  end
  object qryCode: TFDQuery
    Connection = conn
    Left = 232
    Top = 152
  end
end
