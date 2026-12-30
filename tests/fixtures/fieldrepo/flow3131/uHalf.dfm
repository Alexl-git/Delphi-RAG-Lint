object frmHalf: TfrmHalf
  Left = 0
  Top = 0
  Caption = 'Half'
  ClientHeight = 400
  ClientWidth = 600
  object grdHalf: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    object tvHalf: TcxGridDBTableView
      DataController.DataSource = dsHalf
      object tvHalfORDER_ID: TcxGridDBColumn
        DataBinding.FieldName = 'ORDER_ID'
      end
    end
    object lvlHalf: TcxGridLevel
      GridView = tvHalf
    end
  end
  object dsHalf: TDataSource
    DataSet = qryHalf
  end
  object qryHalf: TFDQuery
    OnCalcFields = qryHalfCalcFields
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, ORDER_DATE, QTY, PRICE, TAX_RATE FROM ORDERS WHERE QTY > 11')
    object qryHalfORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
    object qryHalfORDER_DATE: TDateField
      FieldName = 'ORDER_DATE'
    end
    object qryHalfQTY: TIntegerField
      FieldName = 'QTY'
    end
    object qryHalfPRICE: TBCDField
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
    object qryHalfTAX_RATE: TBCDField
      Precision = 5
      Size = 2
      FieldName = 'TAX_RATE'
    end
    object qryHalfAMOUNT: TCurrencyField
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'AMOUNT'
    end
  end
end
