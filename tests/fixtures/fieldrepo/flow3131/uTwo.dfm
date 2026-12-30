object frmTwo: TfrmTwo
  Left = 0
  Top = 0
  Caption = 'Two'
  ClientHeight = 400
  ClientWidth = 600
  object grdTwo: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    object tvTwo: TcxGridDBTableView
      DataController.DataSource = dsTwo
    end
    object lvlTwo: TcxGridLevel
      GridView = tvTwo
    end
  end
  object dsTwo: TDataSource
    DataSet = qryTwo
  end
  object qryTwo: TFDQuery
    OnCalcFields = qryTwoCalcFields
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, ORDER_DATE, QTY, PRICE, TAX_RATE FROM ORDERS ')
    object qryTwoORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
    object qryTwoQTY: TIntegerField
      FieldName = 'QTY'
    end
    object qryTwoPRICE: TBCDField
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
    object qryTwoB: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'B'
    end
    object qryTwoA: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'A'
    end
    object qryTwoC: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'C'
    end
  end
end
