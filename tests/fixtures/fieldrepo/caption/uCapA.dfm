object frmCapA: TfrmCapA
  Left = 0
  Top = 0
  Caption = 'Caption rule A'
  object tblParts: TTable
    DatabaseName = 'MIC'
    TableName = 'Parts.DB'
    object tblPartsPARTNO: TIntegerField
      DisplayLabel = 'Part number'
      FieldName = 'PartNo'
    end
    object tblPartsDESCR: TStringField
      DisplayLabel = 'DESCR'
      FieldName = 'Descr'
      Size = 30
    end
    object tblPartsQTY: TIntegerField
      DisplayLabel = 'Min~pcs'
      FieldName = 'Qty'
    end
  end
  object tblParts2: TTable
    DatabaseName = 'MIC'
    TableName = 'Parts.DB'
    object tblParts2NOTE: TStringField
      DisplayLabel = 'Remark'
      FieldName = 'Note'
      Size = 30
    end
  end
  object tblParts3: TTable
    DatabaseName = 'MIC'
    TableName = 'Parts.DB'
    object tblParts3NOTE: TStringField
      DisplayLabel = 'Comment'
      FieldName = 'Note'
      Size = 30
    end
  end
  object tblParts4: TTable
    DatabaseName = 'MIC'
    TableName = 'Parts.DB'
    object tblParts4NOTE: TStringField
      DisplayLabel = 'Comment'
      FieldName = 'Note'
      Size = 30
    end
  end
end