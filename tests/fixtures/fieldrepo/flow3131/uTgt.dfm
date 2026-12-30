object frmTgt: TfrmTgt
  Left = 0
  Top = 0
  Caption = 'Tgt'
  ClientHeight = 400
  ClientWidth = 600
  object grdTgt: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    object tvTgt: TcxGridDBTableView
      DataController.DataSource = dsTgt
    end
    object lvlTgt: TcxGridLevel
      GridView = tvTgt
    end
  end
  object dsTgt: TDataSource
    DataSet = qryTgt
  end
  object qryTgt: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, ORDER_DATE, QTY, PRICE, TAX_RATE FROM ORDERS ')
    object qryTgtORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
    object qryTgtQTY: TIntegerField
      FieldName = 'QTY'
    end
    object qryTgtPRICE: TBCDField
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
  end
end
