object frmRc3: TfrmRc3
  Left = 0
  Top = 0
  Caption = 'Rc3'
  object tbl3: TTable
    TableName = 'T'
    object tbl3A: TIntegerField
      DisplayLabel = 'Alfa'
      FieldName = 'A'
    end
    object tbl3C: TIntegerField
      DisplayLabel = 'C'
      FieldName = 'C'
    end
    object tbl3E: TFloatField
      FieldName = 'E'
    end
    object tbl3J: TStringField
      OnGetText = tbl3JGetText
      Size = 30
      FieldName = 'J'
    end
  end
end
