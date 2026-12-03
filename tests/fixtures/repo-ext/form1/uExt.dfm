object frmExt: TfrmExt
  Caption = 'Ext'
  object qryCust: TFDQuery
    UpdateOptions.UpdateTableName = 'CUSTOMER'
  end
  object qryOrd: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object qryOrdNAME1: TStringField
      FieldName = 'NAME1'
    end
    object qryOrdNAME2: TStringField
      FieldName = 'NAME2'
      OnGetText = qryOrdNAME2GetText
    end
    object qryOrdNAME3: TStringField
      FieldName = 'NAME3'
      OnGetText = qryOrdNAME3GetText
    end
    object qryOrdNAME4: TStringField
      FieldName = 'NAME4'
    end
    object qryOrdNAME5: TStringField
      FieldName = 'NAME5'
    end
    object qryOrdNAME6: TStringField
      FieldName = 'NAME6'
      OnGetText = qryOrdNAME6GetText
    end
  end
  object dsOrd: TDataSource
    DataSet = qryOrd
  end
  object grid: TcxGrid
    object viewOrd: TcxGridDBTableView
      DataController.DataSource = dsOrd
      object colQty: TcxGridDBColumn
        DataBinding.FieldName = 'QTY'
      end
      object colTotal: TcxGridDBColumn
        DataBinding.FieldName = 'TOTAL'
      end
      object colCust: TcxGridDBColumn
        DataBinding.FieldName = 'CUSTNAME'
      end
      object colSum: TcxGridDBColumn
        DataBinding.FieldName = 'SUMQ'
      end
      object colInt: TcxGridDBColumn
        DataBinding.FieldName = 'INTCALC'
      end
      object colTotRo: TcxGridDBColumn
        DataBinding.FieldName = 'TOTRO'
        Properties.ReadOnly = True
      end
      object colTotNoEd: TcxGridDBColumn
        DataBinding.FieldName = 'TOTNOED'
        Options.Editing = False
      end
      object colUnknown: TcxGridDBColumn
        DataBinding.FieldName = 'FOOBAR'
      end
      object colDraw1: TcxGridDBColumn
        DataBinding.FieldName = 'DRAW1'
      end
      object colDraw2: TcxGridDBColumn
        DataBinding.FieldName = 'DRAW2'
        OnCustomDrawCell = colDraw2CustomDrawCell
      end
      object colDraw3a: TcxGridDBColumn
        DataBinding.FieldName = 'DRAW3'
      end
      object colDraw3b: TcxGridDBColumn
        DataBinding.FieldName = 'DRAW3'
        OnCustomDrawCell = colDraw3bCustomDrawCell
      end
      object colDisp1: TcxGridDBColumn
        DataBinding.FieldName = 'DISP1'
        OnGetDisplayText = colDisp1GetDisplayText
      end
    end
    object viewRo: TcxGridDBTableView
      DataController.DataSource = dsOrd
      OptionsData.Editing = False
      object colTotView: TcxGridDBColumn
        DataBinding.FieldName = 'TOTVIEW'
      end
    end
  end
end
