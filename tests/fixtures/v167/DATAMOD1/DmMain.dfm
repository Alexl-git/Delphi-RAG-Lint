object dmMain: TdmMain
  Height = 300
  Width = 400
  object conn: TFDConnection
    Params.Strings = (
      'DriverID=FB')
    LoginPrompt = False
    Left = 40
    Top = 16
  end
  object trn: TFDTransaction
    Connection = conn
    Left = 40
    Top = 72
  end
  object qryCust: TFDQuery
    BeforePost = qryCustBeforePost
    Connection = conn
    Transaction = trn
    UpdateObject = updCust
    SQL.Strings = (
      'SELECT * FROM CUST')
    Left = 120
    Top = 16
    object qryCustNAME: TStringField
      FieldName = 'NAME'
      Size = 40
    end
  end
  object updCust: TFDUpdateSQL
    Connection = conn
    Left = 120
    Top = 72
  end
  object dsCust: TDataSource
    DataSet = qryCust
    Left = 200
    Top = 16
  end
  object qryOrders: TFDQuery
    Connection = conn
    SQL.Strings = (
      'SELECT * FROM ORDERS')
    Left = 200
    Top = 72
  end
  object qryUnused: TFDQuery
    Connection = conn
    SQL.Strings = (
      'SELECT * FROM OLDSTUFF')
    Left = 280
    Top = 16
  end
end
