object FDMData: TFDMData
  Height = 300
  Width = 400
  object qryOrders: TFDQuery
    SQL.Strings = (
      'SELECT ORDID, CUSTID, STATUSID'
      '  FROM ORDERS')
    UpdateOptions.UpdateTableName = 'ORDERS'
    Left = 40
    Top = 24
    object qryOrdersORDID: TIntegerField
      FieldName = 'ORDID'
    end
    object qryOrdersSTATUSID: TIntegerField
      FieldName = 'STATUSID'
    end
    object qryOrdersSTATUSNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'STATUSNAME'
      LookupDataSet = tblStatuses
      LookupKeyFields = 'STATUSID'
      LookupResultField = 'STATUSNAME'
      KeyFields = 'STATUSID'
      Size = 20
      Lookup = True
    end
  end
  object dsOrders: TDataSource
    DataSet = qryOrders
    Left = 40
    Top = 80
  end
  object tblLines: TFDTable
    MasterSource = dsOrders
    MasterFields = 'ORDID'
    TableName = 'ORDER_LINES'
    Left = 120
    Top = 24
  end
  object dsLines: TDataSource
    DataSet = tblLines
    Left = 120
    Top = 80
  end
  object tblStatuses: TFDTable
    TableName = 'STATUSES'
    Left = 200
    Top = 24
  end
  object qryCycleA: TFDQuery
    MasterSource = dsCycleB
    SQL.Strings = (
      'SELECT PRODID, GROUPID FROM PRODUCTS')
    Left = 40
    Top = 160
  end
  object dsCycleA: TDataSource
    DataSet = qryCycleA
    Left = 40
    Top = 220
  end
  object qryCycleB: TFDQuery
    MasterSource = dsCycleA
    SQL.Strings = (
      'SELECT GROUPID FROM PRODGROUPS')
    Left = 120
    Top = 160
  end
  object dsCycleB: TDataSource
    DataSet = qryCycleB
    Left = 120
    Top = 220
  end
end