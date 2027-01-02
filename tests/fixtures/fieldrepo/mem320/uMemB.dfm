object frmMemB: TfrmMemB
  Caption = 'MemB'
  object memB: TFDMemTable
    object memBRID: TIntegerField
      FieldName = 'RID'
    end
    object memBSTATUS: TIntegerField
      FieldName = 'STATUS'
    end
    object memBQTY: TStringField
      Size = 10
      FieldName = 'QTY'
    end
    object memBEXTRA: TIntegerField
      FieldName = 'EXTRA'
    end
  end
  object memC: TFDMemTable
    object memCRID: TIntegerField
      FieldName = 'RID'
    end
    object memCOTHER: TIntegerField
      FieldName = 'OTHER'
    end
  end
  object memEmpty: TFDMemTable
  end
  object dsq: TDataSource
    DataSet = memB
  end
  object grd: TcxGrid
    Left = 0
    object tvMemB: TcxGridDBTableView
      DataController.DataSource = dsq
      object tvMemBSTATUS: TcxGridDBColumn
        DataBinding.FieldName = 'STATUS'
      end
      object tvMemBQTY: TcxGridDBColumn
        DataBinding.FieldName = 'QTY'
      end
    end
    object lvl: TcxGridLevel
      GridView = tvMemB
    end
  end
end
