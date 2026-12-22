object frmExt2: TfrmExt2
  Caption = 'Ext2'
  object qryOrd: TFDQuery
    UpdateOptions.KeyFields = 'ID2'
    UpdateOptions.GeneratorName = 'GEN_Y'
    UpdateOptions.UpdateTableName = 'ORDERS'
    object qryOrdFDISP: TFloatField
      FieldName = 'FDISP'
      DisplayFormat = '0.00'
    end
    object qryOrdFDISP2: TFloatField
      FieldName = 'FDISP2'
      DisplayFormat = '#,0.00'
    end
    object qryOrdFEDIT: TFloatField
      FieldName = 'FEDIT'
      EditFormat = '0'
    end
    object qryOrdFVIS1: TStringField
      FieldName = 'FVIS1'
    end
    object qryOrdFVIS2: TStringField
      FieldName = 'FVIS2'
      Visible = False
    end
    object qryOrdFVIS3: TStringField
      FieldName = 'FVIS3'
      Visible = False
    end
    object qryOrdFSTATE: TIntegerField
      FieldName = 'FSTATE'
    end
    object qryOrdFSTATE2: TIntegerField
      FieldName = 'FSTATE2'
    end
    object qryOrdFSTATE3: TIntegerField
      FieldName = 'FSTATE3'
    end
  end
  object qryItem: TFDQuery
    UpdateOptions.KeyFields = 'ID'
    UpdateOptions.GeneratorName = 'GEN_I'
    UpdateOptions.UpdateTableName = 'ITEMS'
  end
  object qryCust: TFDQuery
    UpdateOptions.KeyFields = 'B;A'
    UpdateOptions.UpdateTableName = 'CUSTOMER'
  end
  object qryCode: TFDQuery
    UpdateOptions.GeneratorName = 'GEN_Z'
    UpdateOptions.UpdateTableName = 'CODES'
  end
  object qryExc: TFDQuery
    UpdateOptions.KeyFields = 'X'
    UpdateOptions.UpdateTableName = 'EXC'
  end
  object dsOrd: TDataSource
    DataSet = qryOrd
  end
  object grid: TcxGrid
    object viewOrd: TcxGridDBTableView
      DataController.DataSource = dsOrd
      object colVisC: TcxGridDBColumn
        DataBinding.FieldName = 'FVISC'
      end
      object colFmt: TcxGridDBColumn
        DataBinding.FieldName = 'FCOLFMT'
        Properties.DisplayFormat = '0'
      end
      object colFmtOk: TcxGridDBColumn
        DataBinding.FieldName = 'FCOLOK'
        Properties.DisplayFormat = '0.00'
      end
    end
  end
  object grid2: TcxGrid
    object viewCtrl: TcxGridDBTableView
      object colCtrl: TcxGridDBColumn
        DataBinding.FieldName = 'CUSED'
      end
    end
  end
end
