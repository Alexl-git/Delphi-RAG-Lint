object frmHand: TfrmHand
  Left = 0
  Top = 0
  Caption = 'Hand'
  ClientHeight = 400
  ClientWidth = 600
  object grdHand: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    object tvHand: TcxGridDBTableView
      DataController.DataSource = dsHand
    end
    object lvlHand: TcxGridLevel
      GridView = tvHand
    end
  end
  object dsHand: TDataSource
    DataSet = qryHand
  end
  object qryHand: TFDQuery
    OnCalcFields = qryHandCalcFields
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, ORDER_DATE, QTY, PRICE, TAX_RATE FROM ORDERS ')
    object qryHandORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
    object qryHandQTY: TIntegerField
      FieldName = 'QTY'
    end
    object qryHandPRICE: TBCDField
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
    object qryHandA: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'A'
    end
    object qryHandB: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'B'
    end
    object qryHandC: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'C'
    end
  end
end
