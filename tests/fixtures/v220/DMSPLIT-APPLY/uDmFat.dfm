object DmFat: TDmFat
  OldCreateOrder = False
  Height = 300
  Width = 400
  object conMain: TFDConnection
    Params.Strings = (
      'DriverID=FB')
    Transaction = trnMain
    Left = 16
    Top = 16
  end
  object trnMain: TFDTransaction
    Connection = conMain
    Left = 16
    Top = 64
  end
  object updShared: TFDUpdateSQL
    Connection = conMain
    Left = 16
    Top = 112
  end
  object qryCust: TFDQuery
    BeforePost = qryCustBeforePost
    Connection = conMain
    UpdateObject = updShared
    SQL.Strings = (
      'select * from CUSTOMER')
    Left = 96
    Top = 16
    object qryCustNAME: TStringField
      FieldName = 'NAME'
    end
    object qryCustCOUNTRY: TStringField
      FieldKind = fkLookup
      FieldName = 'COUNTRY'
      LookupDataSet = qryCountry
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'COUNTRY_ID'
      Lookup = True
    end
  end
  object dsCust: TDataSource
    DataSet = qryCust
    Left = 96
    Top = 64
  end
  object qryCustOrders: TFDQuery
    Connection = conMain
    MasterSource = dsCust
    MasterFields = 'ID'
    SQL.Strings = (
      'select * from ORDERS where CUST_ID = :ID')
    Left = 96
    Top = 112
  end
  object qryCountry: TFDQuery
    Connection = conMain
    SQL.Strings = (
      'select * from COUNTRY')
    Left = 96
    Top = 160
  end
  object qryOrder: TFDQuery
    AfterOpen = qryOrderAfterOpen
    Connection = conMain
    UpdateObject = updShared
    SQL.Strings = (
      'select * from ORDERS')
    Left = 176
    Top = 16
  end
  object dsOrder: TDataSource
    DataSet = qryOrder
    Left = 176
    Top = 64
  end
  object qryOrderItems: TFDQuery
    Connection = conMain
    SQL.Strings = (
      'select * from ORDER_ITEMS')
    Left = 176
    Top = 112
  end
  object qryLog: TFDQuery
    Connection = conMain
    SQL.Strings = (
      'insert into APP_LOG (MSG) values (:MSG)')
    Left = 256
    Top = 16
  end
end
