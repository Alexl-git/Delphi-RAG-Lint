object frmItems: TfrmItems
  Left = 0
  Top = 0
  Caption = 'Items'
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
    object qryItemsUNITNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'UNITNAME'
      LookupDataSet = qryUnits2
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'UNITID'
      LookupCache = True
      ReadOnly = True
      Tag = 7
      Size = 30
      Lookup = True
    end
    object qryItemsTOTAL: TFloatField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      DisplayLabel = 'Total'
      ProviderFlags = []
      Tag = 3
      OnGetText = qryItemsTOTALGetText
      Calculated = True
    end
    object qryItemsSUMQ: TAggregateField
      FieldName = 'SUMQ'
      Active = True
      Visible = True
      Expression = 'SUM(QTY)'
      GroupingLevel = 1
      IndexName = 'ixUnit'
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