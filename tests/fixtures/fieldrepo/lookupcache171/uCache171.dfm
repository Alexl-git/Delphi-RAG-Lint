object frmCache171: TfrmCache171
  object tblOrders: TFDTable
    TableName = 'ORDERS'
    object tblOrdersREGION: TIntegerField
      FieldName = 'REGION'
    end
    object tblOrdersCUST: TIntegerField
      FieldName = 'CUST'
    end
    object tblOrdersSTAT: TIntegerField
      FieldName = 'STAT'
    end
    object tblOrdersUNITID: TIntegerField
      FieldName = 'UNITID'
    end
    object tblOrdersCODE: TIntegerField
      FieldName = 'CODE'
    end
    object tblOrdersTAX: TIntegerField
      FieldName = 'TAX'
    end
    object tblOrdersSHAR: TIntegerField
      FieldName = 'SHAR'
    end
    object tblOrdersMYST: TIntegerField
      FieldName = 'MYST'
    end
    object tblOrdersPLAIN: TIntegerField
      FieldName = 'PLAIN'
    end
    object tblOrdersREGNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'REGNAME'
      LookupDataSet = dmCacheData171.tblRegionMem
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'REGION'
      Size = 30
      Lookup = True
    end
    object tblOrdersCUSTNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'CUSTNAME'
      LookupDataSet = memCustomersPreloadedForFastLookup
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CUST'
      Size = 30
      Lookup = True
    end
    object tblOrdersSTATNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'STATNAME'
      LookupDataSet = memStatus
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'STAT'
      Size = 30
      Lookup = True
    end
    object tblOrdersUNITNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'UNITNAME'
      LookupDataSet = memUnit
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'UNITID'
      Size = 30
      Lookup = True
    end
    object tblOrdersCODENAME: TStringField
      FieldKind = fkLookup
      FieldName = 'CODENAME'
      LookupDataSet = memCode
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CODE'
      Size = 30
      Lookup = True
    end
    object tblOrdersTAXNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'TAXNAME'
      LookupDataSet = memTax
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'TAX'
      Size = 30
      Lookup = True
    end
    object tblOrdersSHARNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'SHARNAME'
      LookupDataSet = memShared
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'SHAR'
      Size = 30
      Lookup = True
    end
    object tblOrdersMYSTNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'MYSTNAME'
      LookupDataSet = memMystery
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'MYST'
      Size = 30
      Lookup = True
    end
    object tblOrdersBASE: TIntegerField
      FieldName = 'BASE'
    end
    object tblOrdersBASENAME: TStringField
      FieldKind = fkLookup
      FieldName = 'BASENAME'
      LookupDataSet = memBase
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'BASE'
      Size = 30
      Lookup = True
    end
    object tblOrdersPLAINNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'PLAINNAME'
      LookupDataSet = tblPlain
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'PLAIN'
      Size = 30
      Lookup = True
    end
  end
  object memCustomersPreloadedForFastLookup: TFDMemTable
  end
  object memStatus: TFDMemTable
    object memStatusID: TIntegerField
      FieldName = 'ID'
    end
    object memStatusNAME: TStringField
      FieldName = 'NAME'
      Size = 30
    end
  end
  object memUnit: TFDMemTable
  end
  object memCode: TFDMemTable
  end
  object memTax: TFDMemTable
  end
  object memShared: TFDMemTable
  end
  object memMystery: TFDMemTable
  end
  object memBase: TFDMemTable
  end
  object memBaseLoad: TFDMemTable
  end
  object qryCustomers: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM CUSTOMERS')
  end
  object qryStatus: TFDQuery
  end
  object qryTax: TFDQuery
    SQL.Strings = (
      'SELECT T.ID, G.NAME FROM TAXES T JOIN TAXGROUPS G ON G.ID = T.GRP')
  end
  object tblPlain: TFDTable
    TableName = 'PLAINS'
  end
end
