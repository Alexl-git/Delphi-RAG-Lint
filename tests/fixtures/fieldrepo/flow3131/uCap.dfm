object frmCap: TfrmCap
  Left = 0
  Top = 0
  Caption = 'Cap'
  ClientHeight = 400
  ClientWidth = 600
  object grdCap: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    object tvCap: TcxGridDBTableView
      DataController.DataSource = dsCap
      object tvCapORDER_ID: TcxGridDBColumn
        DataBinding.FieldName = 'ORDER_ID'
      end
    end
    object lvlCap: TcxGridLevel
      GridView = tvCap
    end
  end
  object dsCap: TDataSource
    DataSet = qryCap
  end
  object qryCap: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, ORDER_DATE, QTY, PRICE, TAX_RATE FROM ORDERS WHERE QTY > 12')
    object qryCapORDER_ID: TIntegerField
      DisplayLabel = 'Order_Id'
      FieldName = 'ORDER_ID'
    end
    object qryCapQTY: TIntegerField
      DisplayLabel = 'Qty'
      FieldName = 'QTY'
    end
  end
end
