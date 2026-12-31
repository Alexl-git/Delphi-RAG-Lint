object ShopData: TShopData
  Height = 300
  Width = 400
  object qryOrders: TFDQuery
    BeforePost = qryOrdersBeforePost
    UpdateObject = updOrders
    SQL.Strings = (
      'SELECT *'
      'FROM ORDERS'
      'ORDER BY ID')
    Left = 40
    Top = 40
    object qryOrdersTITLE: TStringField
      DisplayLabel = 'Title of the order'
      DisplayWidth = 25
      FieldName = 'TITLE'
      OnGetText = qryOrdersTITLEGetText
      Size = 20
    end
    object qryOrdersQTY: TIntegerField
      FieldName = 'QTY'
    end
  end
  object updOrders: TFDUpdateSQL
    InsertSQL.Strings = (
      'INSERT INTO ORDERS (ID, QTY)'
      'VALUES (:ID, :QTY)')
    ModifySQL.Strings = (
      'UPDATE ORDERS SET'
      '  TITLE = :TITLE, QTY = :QTY'
      'WHERE ID = :OLD_ID')
    Left = 40
    Top = 90
  end
  object qryCustomers: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME AS TITLE FROM CUSTOMERS')
    Left = 120
    Top = 40
  end
  object memMystery: TFDMemTable
    Left = 200
    Top = 40
  end
  object dsOrders: TDataSource
    DataSet = qryOrders
    Left = 40
    Top = 140
  end
  object dsCustomers: TDataSource
    DataSet = qryCustomers
    Left = 120
    Top = 140
  end
  object dsMystery: TDataSource
    DataSet = memMystery
    Left = 200
    Top = 140
  end
end
