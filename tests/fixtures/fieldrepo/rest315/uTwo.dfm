object frmTwo: TfrmTwo
  Left = 0
  Top = 0
  Caption = 'Two'
  object qryOne: TFDQuery
    SQL.Strings = (
      'SELECT * FROM PARTS')
    object qryOneCOLOR: TStringField
      DisplayLabel = 'Paint'
      FieldName = 'COLOR'
    end
  end
  object qryOther: TFDQuery
    SQL.Strings = (
      'SELECT * FROM PARTS')
    object qryOtherCOLOR: TStringField
      DisplayLabel = 'Coat'
      FieldName = 'COLOR'
    end
  end
end
