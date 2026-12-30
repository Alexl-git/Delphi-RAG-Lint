object frmGrids: TfrmGrids
  Left = 0
  Top = 0
  Caption = 'Grids'
  object grdOld: TDBGrid
    DataSource = dsG
    Columns = <
      item
        Expanded = False
        FieldName = 'COLOR'
        Title.Caption = 'Paint color'
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'SHAPE'
        Visible = True
      end>
  end
  object grdDx: TdxDBGrid
    DataSource = dsG
    object grdDxWIDTH: TdxDBGridMaskColumn
      Caption = 'Strip width'
      FieldName = 'WIDTH'
    end
    object grdDxQTY: TdxDBGridMaskColumn
      Caption = 'Number of pieces'
      FieldName = 'QTY'
    end
    object grdDxFINISH: TdxDBGridMaskColumn
      Caption = 'Surface'
      FieldName = 'FINISH'
    end
    object grdDxFINISH2: TdxDBGridMaskColumn
      Caption = 'Coating'
      FieldName = 'FINISH'
    end
  end
  object grdWw: TwwDBGrid
    Selected.Strings = (
      'GRADE'#9'8'#9'Steel~grade'
      'Color'#9'8'#9'Color'
      'VENDOR'#9'8'#9'Bought from'#9'F')
    DataSource = dsG
  end
  object grdCx: TcxGrid
    object vwCx: TcxGridDBTableView
      DataController.DataSource = dsG
      object vwCxPRICE: TcxGridDBColumn
        Caption = 'Unit price'
        DataBinding.FieldName = 'PRICE'
      end
    end
  end
  object tblG: TTable
    TableName = 'PARTS'
  end
  object tblZ: TTable
    TableName = 'PARTS'
    object tblZWIDTH: TFloatField
      DisplayLabel = 'ZZ'
      FieldName = 'WIDTH'
    end
  end
  object dsG: TIBCDataSource
    DataSet = tblG
  end
end
