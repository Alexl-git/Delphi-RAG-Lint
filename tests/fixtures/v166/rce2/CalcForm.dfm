object CalcFrm: TCalcFrm
  Left = 0
  Top = 0
  Caption = 'CalcFrm'
  object Qry: TFDMemTable
    OnCalcFields = QryCalcFields
    OnNewRecord = QryNewRecord
    object QryNAME: TStringField
      FieldName = 'NAME'
      Size = 20
    end
    object QryPerRec: TFloatField
      FieldKind = fkCalculated
      FieldName = 'PERREC'
    end
  end
end
