object frmEmpty: TfrmEmpty
  Left = 0
  Top = 0
  Caption = 'Empty'
  ClientHeight = 400
  ClientWidth = 600
  object grdEmpty: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    object tvEmpty: TcxGridDBTableView
      DataController.DataSource = dsEmpty
    end
    object lvlEmpty: TcxGridLevel
      GridView = tvEmpty
    end
  end
  object dsEmpty: TDataSource
    DataSet = qryEmpty
  end
  object qryEmpty: TFDQuery
    OnCalcFields = qryEmptyCalcFields
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, ORDER_DATE, QTY, PRICE, TAX_RATE FROM ORDERS ')
    object qryEmptyORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
    object qryEmptyQTY: TIntegerField
      FieldName = 'QTY'
    end
    object qryEmptyPRICE: TBCDField
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
    object qryEmptyA: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'A'
    end
    object qryEmptyB: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'B'
    end
    object qryEmptyC: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'C'
    end
  end
end
