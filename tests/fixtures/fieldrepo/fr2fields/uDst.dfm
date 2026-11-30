object frmDst: TfrmDst
  Left = 0
  Top = 0
  Caption = 'Dst'
  object qryItems: TFDQuery
    SQL.Strings = (
      'SELECT ID, UNITID, QTY FROM ITEMS')
    object qryItemsID: TIntegerField
      FieldName = 'ID'
    end
    object qryItemsUNITID: TIntegerField
      FieldName = 'UNITID'
    end
    object qryItemsQTY: TIntegerField
      FieldName = 'QTY'
      Required = True
    end
  end
  object qryUnits: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM UNITS')
    object qryUnitsID: TIntegerField
      FieldName = 'ID'
    end
    object qryUnitsNAME: TStringField
      FieldName = 'NAME'
      Size = 30
    end
  end
  object qryUnits2: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM UNITS')
    object qryUnits2ID: TIntegerField
      FieldName = 'ID'
    end
    object qryUnits2NAME: TStringField
      FieldName = 'NAME'
      Size = 30
    end
  end
end