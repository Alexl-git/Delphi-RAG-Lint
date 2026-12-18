object CalcOrderFrm: TCalcOrderFrm
  Left = 0
  Top = 0
  Caption = 'CalcOrderFrm'
  object Qry: TFDMemTable
    AfterPost = QryAfterPost
    OnCalcFields = QryCalcFields
    object QryQTY: TIntegerField
      FieldName = 'QTY'
    end
    object QryPRICE: TFloatField
      FieldName = 'PRICE'
    end
    object QryNAME: TStringField
      FieldName = 'NAME'
      Size = 20
    end
    object QryTotal: TFloatField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      Calculated = True
    end
    object QryTax: TFloatField
      FieldKind = fkCalculated
      FieldName = 'TAX'
      Calculated = True
    end
    object QryLabel: TStringField
      FieldKind = fkCalculated
      FieldName = 'LABEL'
      Size = 60
      Calculated = True
    end
    object QryNever: TStringField
      FieldKind = fkCalculated
      FieldName = 'NEVER'
      Calculated = True
    end
    object QryLook: TStringField
      FieldKind = fkLookup
      FieldName = 'LOOK'
      Lookup = True
    end
  end
end
