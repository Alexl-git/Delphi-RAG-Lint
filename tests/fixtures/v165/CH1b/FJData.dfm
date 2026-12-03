object FJData: TFJData
  Height = 300
  Width = 400
  object qryOrders: TFDQuery
    BeforePost = qryOrdersBeforePost
    SQL.Strings = (
      'SELECT ID, STATUS, AMOUNT'
      '  FROM ORDERS'
      ' WHERE ID > 0')
    Left = 40
    Top = 24
    object qryOrdersID: TIntegerField
      FieldName = 'ID'
    end
    object qryOrdersSTATUS: TStringField
      FieldName = 'STATUS'
      OnValidate = qryOrdersSTATUSValidate
      Size = 1
    end
  end
  object dsOrders: TDataSource
    DataSet = qryOrders
    Left = 40
    Top = 80
  end
  object tblCust: TFDTable
    TableName = 'CUSTOMERS'
    Left = 120
    Top = 24
    object tblCustSTATUS: TStringField
      FieldName = 'STATUS'
    end
  end
  object dsCust: TDataSource
    DataSet = tblCust
    Left = 120
    Top = 80
  end
end