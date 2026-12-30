object frmFormats: TfrmFormats
  Left = 0
  Top = 0
  Caption = 'Formats'
  object tblF1: TTable
    TableName = 'PARTS'
    object tblF1WEIGHT: TFloatField
      FieldName = 'WEIGHT'
      DisplayFormat = '0.00'
    end
    object tblF1PRICE: TFloatField
      FieldName = 'PRICE'
      DisplayFormat = '0.0'
    end
  end
  object tblF2: TTable
    TableName = 'PARTS'
    object tblF2WEIGHT: TFloatField
      FieldName = 'WEIGHT'
      DisplayFormat = '0.00'
    end
    object tblF2PRICE: TFloatField
      FieldName = 'PRICE'
      DisplayFormat = '0.000'
    end
  end
  object tblF3: TTable
    TableName = 'PARTS'
    object tblF3WEIGHT: TFloatField
      FieldName = 'WEIGHT'
      DisplayFormat = '#,##0'
    end
  end
end
