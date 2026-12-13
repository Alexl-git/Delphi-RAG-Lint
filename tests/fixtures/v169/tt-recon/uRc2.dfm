object frmRc2: TfrmRc2
  Left = 0
  Top = 0
  Caption = 'Rc2'
  object tbl2: TTable
    TableName = 'T'
    object tbl2A: TIntegerField
      DisplayLabel = 'Alpha'
      FieldName = 'A'
    end
    object tbl2B: TIntegerField
      DisplayLabel = 'Bee'
      FieldName = 'B'
    end
    object tbl2C: TIntegerField
      DisplayLabel = 'C'
      FieldName = 'C'
    end
    object tbl2D: TIntegerField
      DisplayLabel = 'D'
      FieldName = 'D'
    end
    object tbl2E: TFloatField
      FieldName = 'E'
    end
    object tbl2F: TIntegerField
      Required = True
      FieldName = 'F'
    end
    object tbl2G: TIntegerField
      Tag = 2
      FieldName = 'G'
    end
    object tbl2H: TStringField
      OnGetText = tbl2HGetText
      Size = 20
      FieldName = 'H'
    end
    object tbl2I: TIntegerField
      DisplayLabel = 'I'
      FieldName = 'I'
    end
  end
  object ds2: TDataSource
    DataSet = tbl2
  end
  object cxGrid2: TcxGrid
    object cxGrid2DBTableView1: TcxGridDBTableView
      DataController.DataSource = ds2
      object cxGrid2DBTableView1A: TcxGridDBColumn
        DataBinding.FieldName = 'A'
        Width = 90
        Visible = False
      end
    end
  end
end
