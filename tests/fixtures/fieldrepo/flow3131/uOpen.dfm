object frmOpen: TfrmOpen
  Left = 0
  Top = 0
  Caption = 'Open'
  ClientHeight = 400
  ClientWidth = 600
  object grdOpen: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    object tvOpen: TcxGridDBTableView
      DataController.DataSource = dsOpen
      object tvOpenORDER_ID: TcxGridDBColumn
        DataBinding.FieldName = 'ORDER_ID'
      end
      object tvOpenQTY: TcxGridDBColumn
        DataBinding.FieldName = 'QTY'
      end
      object tvOpenPRICE: TcxGridDBColumn
        DataBinding.FieldName = 'PRICE'
      end
      object tvOpenNET: TcxGridDBColumn
        DataBinding.FieldName = 'NET'
      end
      object tvOpenTAX: TcxGridDBColumn
        DataBinding.FieldName = 'TAX'
      end
      object tvOpenAMOUNT: TcxGridDBColumn
        DataBinding.FieldName = 'AMOUNT'
      end
    end
    object lvlOpen: TcxGridLevel
      GridView = tvOpen
    end
  end
  object dsOpen: TDataSource
    DataSet = qryOpen
  end
  object qryOpen: TFDQuery
    OnCalcFields = qryOpenCalcFields
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, ORDER_DATE, QTY, PRICE, TAX_RATE FROM ORDERS WHERE ORDER_DATE IS NULL')
    object qryOpenORDER_ID: TIntegerField
      DisplayLabel = 'Order no.'
      FieldName = 'ORDER_ID'
    end
    object qryOpenORDER_DATE: TDateField
      DisplayLabel = 'Ordered on'
      DisplayFormat = 'yyyy-mm-dd'
      FieldName = 'ORDER_DATE'
    end
    object qryOpenQTY: TIntegerField
      DisplayLabel = 'Quantity'
      FieldName = 'QTY'
    end
    object qryOpenPRICE: TBCDField
      DisplayLabel = 'Unit price'
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
    object qryOpenTAX_RATE: TBCDField
      DisplayLabel = 'Tax %'
      Precision = 5
      Size = 2
      FieldName = 'TAX_RATE'
    end
    object qryOpenAMOUNT: TCurrencyField
      FieldKind = fkCalculated
      DisplayLabel = 'Total'
      Calculated = True
      FieldName = 'AMOUNT'
    end
    object qryOpenNET: TCurrencyField
      FieldKind = fkCalculated
      DisplayLabel = 'Net'
      Calculated = True
      FieldName = 'NET'
    end
    object qryOpenTAX: TCurrencyField
      FieldKind = fkCalculated
      DisplayLabel = 'Tax'
      Calculated = True
      FieldName = 'TAX'
    end
  end
end
