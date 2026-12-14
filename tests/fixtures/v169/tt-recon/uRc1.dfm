object frmRc1: TfrmRc1
  Left = 0
  Top = 0
  Caption = 'Rc1'
  object tblT: TTable
    TableName = 'T'
    object tblTA: TIntegerField
      DisplayLabel = 'Alpha'
      FieldName = 'A'
    end
    object tblTB: TIntegerField
      DisplayLabel = 'Beta'
      FieldName = 'B'
    end
    object tblTC: TIntegerField
      DisplayLabel = 'C'
      FieldName = 'C'
    end
    object tblTD: TIntegerField
      DisplayLabel = 'D'
      FieldName = 'D'
    end
    object tblTE: TFloatField
      Precision = 2
      FieldName = 'E'
    end
    object tblTF: TIntegerField
      ReadOnly = True
      FieldName = 'F'
    end
    object tblTG: TIntegerField
      Tag = 1
      FieldName = 'G'
    end
    object tblTH: TStringField
      OnGetText = tblTHGetText
      Size = 20
      FieldName = 'H'
    end
    object tblTI: TIntegerField
      DisplayLabel = 'I'
      FieldName = 'I'
    end
    object tblTJ: TStringField
      OnGetText = tblTJGetText
      Size = 30
      FieldName = 'J'
    end
  end
  object dsT: TDataSource
    DataSet = tblT
  end
  object cxGrid1: TcxGrid
    object cxGrid1DBTableView1: TcxGridDBTableView
      DataController.DataSource = dsT
      object cxGrid1DBTableView1A: TcxGridDBColumn
        DataBinding.FieldName = 'A'
        Width = 50
      end
      object cxGrid1DBTableView1C: TcxGridDBColumn
        Caption = 'Cee'
        DataBinding.FieldName = 'C'
      end
    end
  end
end
