object frmRest: TfrmRest
  Left = 0
  Top = 0
  Caption = 'Rest'
  object grdParts: TDBGrid
    DataSource = dsParts
    Columns = <
      item
        Expanded = False
        FieldName = 'LOT'
        Title.Caption = 'Lot number'
        Width = 70
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'NOTE'
        Title.Caption = 'Remarks'
        Width = 90
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'EXTRA'
        Title.Caption = 'Extra'
        Width = 40
        Visible = True
      end>
  end
  object grdNew: TDBGrid
    DataSource = dsAll
  end
  object grdCx: TcxGrid
    object vwCx: TcxGridDBTableView
      DataController.DataSource = dsAll
    end
    object levCx: TcxGridLevel
      GridView = vwCx
    end
  end
  object qryParts: TFDQuery
    SQL.Strings = (
      'SELECT * FROM PARTS')
    object qryPartsLOT: TIntegerField
      FieldName = 'LOT'
    end
  end
  object dsParts: TDataSource
    DataSet = qryParts
  end
  object qryAll: TFDQuery
    SQL.Strings = (
      'SELECT * FROM PARTS')
  end
  object dsAll: TDataSource
    DataSet = qryAll
  end
end
