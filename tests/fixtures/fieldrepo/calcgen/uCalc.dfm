object dmCalc: TdmCalc
  Height = 150
  Width = 215
  object memLines: TFDMemTable
    OnCalcFields = memLinesCalcFields
    UpdateOptions.UpdateTableName = 'LINES'
    Left = 40
    Top = 24
    object memLinesID: TIntegerField
      FieldName = 'ID'
    end
    object memLinesQTY: TIntegerField
      FieldName = 'QTY'
    end
    object memLinesPRICE: TFloatField
      FieldName = 'PRICE'
    end
    object memLinesGROSS: TFloatField
      FieldKind = fkCalculated
      FieldName = 'GROSS'
      Calculated = True
    end
    object memLinesVAT: TFloatField
      FieldKind = fkCalculated
      FieldName = 'VAT'
      Calculated = True
    end
    object memLinesTOTAL: TFloatField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      Calculated = True
    end
  end
end
