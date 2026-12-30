object frmBase: TfrmBase
  Left = 0
  Top = 0
  Caption = 'Base'
  object tblParts: TTable
    TableName = 'PARTS'
    object tblPartsHEAT: TIntegerField
      FieldName = 'HEAT'
    end
    object tblPartsQTY: TIntegerField
      DisplayLabel = 'Pieces'
      FieldName = 'QTY'
    end
  end
  object dsParts: TDataSource
    DataSet = tblParts
  end
  object dsLate: TDataSource
  end
end
