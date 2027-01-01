object frmMemA: TfrmMemA
  Caption = 'MemA'
  object memA: TFDMemTable
    object memARID: TIntegerField
      FieldName = 'RID'
    end
    object memASTATUS: TIntegerField
      OnGetText = memASTATUSGetText
      FieldName = 'STATUS'
    end
    object memANAME: TStringField
      Size = 20
      FieldName = 'NAME'
    end
    object memAQTY: TIntegerField
      FieldName = 'QTY'
    end
    object memARATE: TIntegerField
      OnGetText = memARATEGetText
      FieldName = 'RATE'
    end
  end
  object dsq: TDataSource
    DataSet = memA
  end
  object grd: TcxGrid
    Left = 0
    object tvMemA: TcxGridDBTableView
      DataController.DataSource = dsq
      object tvMemAQTY: TcxGridDBColumn
        DataBinding.FieldName = 'QTY'
      end
      object tvMemASTATUS: TcxGridDBColumn
        DataBinding.FieldName = 'STATUS'
        OnCustomDrawCell = tvMemASTATUSCustomDrawCell
      end
    end
    object lvl: TcxGridLevel
      GridView = tvMemA
    end
  end
end
