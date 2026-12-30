object frmJoin: TfrmJoin
  Caption = 'Join'
  object qJ: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT O.ORDER_ID, O.QTY, O.PRICE, C.NAME, C.DISCOUNT FROM ORDERS O JOIN CUSTOMERS C ON C.CUSTOMER_ID = O.CUSTOMER_ID')
    object qJORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
    object qJQTY: TIntegerField
      FieldName = 'QTY'
    end
    object qJPRICE: TBCDField
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
    object qJNAME: TStringField
      Size = 40
      FieldName = 'NAME'
    end
  end
  object dsqJ: TDataSource
    DataSet = qJ
  end
  object grdqJ: TcxGrid
    Left = 0
    object tvqJ: TcxGridDBTableView
      DataController.DataSource = dsqJ
    end
    object lvlqJ: TcxGridLevel
      GridView = tvqJ
    end
  end
end
