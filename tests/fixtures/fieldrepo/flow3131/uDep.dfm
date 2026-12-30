object frmDep: TfrmDep
  Left = 0
  Top = 0
  Caption = 'Dep'
  ClientHeight = 400
  ClientWidth = 600
  object grdDep: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    object tvDep: TcxGridDBTableView
      DataController.DataSource = dsDep
      object tvDepORDER_ID: TcxGridDBColumn
        DataBinding.FieldName = 'ORDER_ID'
      end
    end
    object lvlDep: TcxGridLevel
      GridView = tvDep
    end
  end
  object dsDep: TDataSource
    DataSet = qryDep
  end
  object qryDep: TFDQuery
    OnCalcFields = qryDepCalcFields
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, ORDER_DATE, QTY, PRICE, TAX_RATE FROM ORDERS WHERE QTY > 10')
    object qryDepORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
    object qryDepORDER_DATE: TDateField
      FieldName = 'ORDER_DATE'
    end
    object qryDepQTY: TIntegerField
      FieldName = 'QTY'
    end
    object qryDepPRICE: TBCDField
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
    object qryDepTAX_RATE: TBCDField
      Precision = 5
      Size = 2
      FieldName = 'TAX_RATE'
    end
    object qryDepDISCOUNTED: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'DISCOUNTED'
    end
  end
end
