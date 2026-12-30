object frmOne: TfrmOne
  Left = 0
  Top = 0
  Caption = 'One'
  ClientHeight = 400
  ClientWidth = 600
  object grdOne: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    object tvOne: TcxGridDBTableView
      DataController.DataSource = dsOne
    end
    object lvlOne: TcxGridLevel
      GridView = tvOne
    end
  end
  object dsOne: TDataSource
    DataSet = qryOne
  end
  object qryOne: TFDQuery
    OnCalcFields = qryOneCalcFields
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, ORDER_DATE, QTY, PRICE, TAX_RATE FROM ORDERS ')
    object qryOneORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
    object qryOneQTY: TIntegerField
      FieldName = 'QTY'
    end
    object qryOnePRICE: TBCDField
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
    object qryOneA: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'A'
    end
    object qryOneB: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'B'
    end
    object qryOneC: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'C'
    end
  end
end
