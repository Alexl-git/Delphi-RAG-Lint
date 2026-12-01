object frmCapB: TfrmCapB
  Left = 0
  Top = 0
  Caption = 'Caption rule B'
  object tblParts: TTable
    DatabaseName = 'MIC'
    TableName = 'Parts.DB'
    object tblPartsPARTNO: TIntegerField
      DisplayLabel = 'Part no.'
      FieldName = 'PartNo'
    end
    object tblPartsDESCR: TStringField
      DisplayLabel = 'Description'
      FieldName = 'Descr'
      Size = 30
    end
    object tblPartsQTY: TIntegerField
      DisplayLabel = 'Min  pcs '
      FieldName = 'Qty'
    end
    object tblPartsNOTE: TStringField
      DisplayLabel = 'Comment'
      FieldName = 'Note'
      Size = 30
    end
  end
end