object frmPart: TfrmPart
  Caption = 'Part'
  object qryCust: TFDQuery
    SQL.Strings = (
      'SELECT CUSTOMER_ID, NAME, DISCOUNT FROM CUSTOMERS')
  end
  object qP: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, QTY FROM ORDERS')
    object qPORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
  end
  object dsqP: TDataSource
    DataSet = qP
  end
  object grdqP: TcxGrid
    Left = 0
    object tvqP: TcxGridDBTableView
      DataController.DataSource = dsqP
    end
    object lvlqP: TcxGridLevel
      GridView = tvqP
    end
  end
end
