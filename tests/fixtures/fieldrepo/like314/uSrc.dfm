object frmSrc: TfrmSrc
  Caption = 'Src'
  object qryCust: TFDQuery
    SQL.Strings = (
      'SELECT CUSTOMER_ID, NAME, DISCOUNT FROM CUSTOMERS')
  end
  object qA: TFDQuery
    OnCalcFields = qACalcFields
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, QTY, PRICE, STATUS, NOTE FROM ORDERS WHERE STATUS = 0')
    object qAORDER_ID: TIntegerField
      DisplayLabel = 'Order no.'
      FieldName = 'ORDER_ID'
    end
    object qACUSTOMER_ID: TIntegerField
      DisplayLabel = 'Customer no.'
      Visible = False
      FieldName = 'CUSTOMER_ID'
    end
    object qAQTY: TIntegerField
      DisplayLabel = 'Quantity'
      DisplayWidth = 8
      OnValidate = qAQTYValidate
      FieldName = 'QTY'
    end
    object qAPRICE: TBCDField
      DisplayLabel = 'Unit price'
      DisplayFormat = '#,##0.00'
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
    object qASTATUS: TSmallintField
      DisplayLabel = 'State'
      OnGetText = qASTATUSGetText
      FieldName = 'STATUS'
    end
    object qANOTE: TStringField
      DisplayLabel = 'Remark'
      Size = 60
      FieldName = 'NOTE'
    end
    object qACUST_NAME: TStringField
      DisplayLabel = 'Customer'
      FieldKind = fkLookup
      LookupDataSet = qryCust
      LookupKeyFields = 'CUSTOMER_ID'
      LookupResultField = 'NAME'
      KeyFields = 'CUSTOMER_ID'
      Size = 40
      Lookup = True
      FieldName = 'CUST_NAME'
    end
    object qAAMOUNT: TCurrencyField
      DisplayLabel = 'Total'
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'AMOUNT'
    end
    object qAGROSS: TCurrencyField
      DisplayLabel = 'Gross total'
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'GROSS'
    end
    object qAREBATE: TCurrencyField
      DisplayLabel = 'Rebate given'
      FieldKind = fkCalculated
      Calculated = True
      FieldName = 'REBATE'
    end
  end
  object dsqA: TDataSource
    DataSet = qA
  end
  object grdqA: TcxGrid
    Left = 0
    object tvqA: TcxGridDBTableView
      DataController.DataSource = dsqA
      object tvqAQTY: TcxGridDBColumn
        Caption = 'Pieces'
        DataBinding.FieldName = 'QTY'
        Width = 50
      end
      object tvqAORDER_ID: TcxGridDBColumn
        DataBinding.FieldName = 'ORDER_ID'
        Width = 70
      end
      object tvqAAMOUNT: TcxGridDBColumn
        DataBinding.FieldName = 'AMOUNT'
        Options.Editing = False
        Width = 90
      end
      object tvqAGROSS: TcxGridDBColumn
        Caption = 'Gross'
        DataBinding.FieldName = 'GROSS'
        Options.Editing = False
        Width = 90
      end
      object tvqAREBATE: TcxGridDBColumn
        DataBinding.FieldName = 'REBATE'
        Options.Editing = False
        Width = 80
      end
      object tvqAPRICE: TcxGridDBColumn
        DataBinding.FieldName = 'PRICE'
        OnCustomDrawCell = tvqAPRICECustomDrawCell
        Width = 60
      end
      object tvqACUST_NAME: TcxGridDBColumn
        DataBinding.FieldName = 'CUST_NAME'
        Width = 160
      end
    end
    object lvlqA: TcxGridLevel
      GridView = tvqA
    end
  end
  object qB: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT ORDER_ID, CUSTOMER_ID, QTY, PRICE, STATUS, NOTE FROM ORDERS WHERE STATUS = 1')
    object qBORDER_ID: TIntegerField
      FieldName = 'ORDER_ID'
    end
    object qBCUSTOMER_ID: TIntegerField
      FieldName = 'CUSTOMER_ID'
    end
    object qBQTY: TIntegerField
      FieldName = 'QTY'
    end
    object qBPRICE: TBCDField
      Precision = 15
      Size = 2
      FieldName = 'PRICE'
    end
    object qBSTATUS: TSmallintField
      FieldName = 'STATUS'
    end
    object qBNOTE: TStringField
      Size = 60
      FieldName = 'NOTE'
    end
  end
  object dsqB: TDataSource
    DataSet = qB
  end
  object grdqB: TcxGrid
    Left = 0
    object tvqB: TcxGridDBTableView
      DataController.DataSource = dsqB
    end
    object lvlqB: TcxGridLevel
      GridView = tvqB
    end
  end
end
