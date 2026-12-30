object dmPlace: TdmPlace
  Height = 150
  Width = 215
  object mem: TFDMemTable
    OnCalcFields = memCalcFields
    UpdateOptions.UpdateTableName = 'LINES'
    object memQTY: TIntegerField
      FieldName = 'QTY'
    end
    object memPRICE: TFloatField
      FieldName = 'PRICE'
    end
    object memMARGIN: TFloatField
      FieldKind = fkCalculated
      FieldName = 'MARGIN'
      Calculated = True
    end
    object memAMOUNT: TFloatField
      FieldKind = fkCalculated
      FieldName = 'AMOUNT'
      Calculated = True
    end
    object memTAX: TFloatField
      FieldKind = fkCalculated
      FieldName = 'TAX'
      Calculated = True
    end
    object memNET: TFloatField
      FieldKind = fkCalculated
      FieldName = 'NET'
      Calculated = True
    end
    object memDISC: TFloatField
      FieldKind = fkCalculated
      FieldName = 'DISC'
      Calculated = True
    end
  end
  object memB: TFDMemTable
    OnCalcFields = memBCalcFields
    UpdateOptions.UpdateTableName = 'LINES'
    object memBQTY: TIntegerField
      FieldName = 'QTY'
    end
    object memBPRICE: TFloatField
      FieldName = 'PRICE'
    end
    object memBMARGIN: TFloatField
      FieldKind = fkCalculated
      FieldName = 'MARGIN'
      Calculated = True
    end
    object memBAMOUNT: TFloatField
      FieldKind = fkCalculated
      FieldName = 'AMOUNT'
      Calculated = True
    end
    object memBTAX: TFloatField
      FieldKind = fkCalculated
      FieldName = 'TAX'
      Calculated = True
    end
    object memBNET: TFloatField
      FieldKind = fkCalculated
      FieldName = 'NET'
      Calculated = True
    end
    object memBDISC: TFloatField
      FieldKind = fkCalculated
      FieldName = 'DISC'
      Calculated = True
    end
  end
end
