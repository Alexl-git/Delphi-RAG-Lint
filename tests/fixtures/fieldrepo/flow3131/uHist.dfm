object frmHist: TfrmHist
  Left = 0
  Top = 0
  Caption = 'Hist'
  ClientHeight = 400
  ClientWidth = 600
  object grdHist: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    object tvHist: TcxGridDBTableView
      DataController.DataSource = dsHist
      object tvHistORDER_ID: TcxGridDBColumn
        DataBinding.FieldName = 'ORDER_ID'
      end
    end
    object lvlHist: TcxGridLevel
      GridView = tvHist
    end
  end
  object dsHist: TDataSource
    DataSet = qryHist
  end
  object qryHist: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, ORDER_DATE, QTY, PRICE, TAX_RATE FROM ORDERS WHERE ORDER_DATE IS NOT NULL')
    object qryHistORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
    object qryHistORDER_DATE: TDateField
      FieldName = 'ORDER_DATE'
    end
    object qryHistQTY: TIntegerField
      FieldName = 'QTY'
    end
  end
end
