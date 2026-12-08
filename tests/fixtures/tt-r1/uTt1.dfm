object frmTt1: TfrmTt1
  Left = 0
  Top = 0
  Caption = 'TT-1'
  OnCreate = FormCreate
  object qryItems: TFDQuery
    SQL.Strings = (
      'SELECT ID, UNITID, QTY, PRICE FROM ITEMS')
    object qryItemsID: TIntegerField
      FieldName = 'ID'
    end
    object qryItemsUNITID: TIntegerField
      FieldName = 'UNITID'
    end
    object qryItemsQTY: TIntegerField
      DisplayLabel = 'Quantity'
      FieldName = 'QTY'
    end
    object qryItemsPRICE: TFloatField
      FieldName = 'PRICE'
      DisplayFormat = '0.00'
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
      Origin = 'NAME'
      Required = True
      ReadOnly = True
      Size = 30
    end
  end
  object memX: TFDMemTable
    OnCalcFields = memXCalcFields
    object memXNAME: TStringField
      DisplayLabel = 'Tool name'
      FieldName = 'NAME'
      Required = True
      EditMask = '>aaa;1;_'
      Size = 40
    end
    object memXQTY: TIntegerField
      FieldName = 'QTY'
    end
    object memXUNITID: TIntegerField
      FieldName = 'UNITID'
    end
    object memXPRICE: TBCDField
      FieldName = 'PRICE'
      Precision = 10
      Size = 2
    end
    object memXTOTAL: TFloatField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      DisplayFormat = '0.0'
      Calculated = True
    end
    object memXDOUBLED: TIntegerField
      FieldKind = fkInternalCalc
      FieldName = 'DOUBLED'
    end
    object memXUNITNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'UNITNAME'
      LookupDataSet = qryUnits
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'UNITID'
      Size = 30
      Lookup = True
    end
    object memXSUMQ: TAggregateField
      FieldName = 'SUMQ'
      Active = True
      Expression = 'SUM(QTY)'
    end
  end
  object memCopy: TFDMemTable
    object memCopyID: TIntegerField
      FieldName = 'ID'
    end
    object memCopyQTY: TIntegerField
      FieldName = 'QTY'
    end
  end
  object memY: TFDMemTable
    FieldDefs = <
      item
        Name = 'UNITID'
        DataType = ftInteger
      end>
    object memYUNITID: TIntegerField
      FieldName = 'UNITID'
    end
    object memYUNITNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'UNITNAME'
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'UNITID'
      Size = 30
      Lookup = True
    end
  end
  object memZ: TFDMemTable
    object memZQTY: TIntegerField
      FieldName = 'QTY'
    end
  end
end
