object frmNew: TfrmNew
  Caption = 'New'
  object qryCust: TFDQuery
    SQL.Strings = (
      'SELECT CUSTOMER_ID, NAME, DISCOUNT FROM CUSTOMERS')
  end
  object qN: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, QTY, PRICE, STATUS, NOTE FROM ORDERS WHERE QTY > 5')
  end
  object dsqN: TDataSource
    DataSet = qN
  end
  object grdqN: TcxGrid
    Left = 0
    object tvqN: TcxGridDBTableView
      DataController.DataSource = dsqN
    end
    object lvlqN: TcxGridLevel
      GridView = tvqN
    end
  end
end
