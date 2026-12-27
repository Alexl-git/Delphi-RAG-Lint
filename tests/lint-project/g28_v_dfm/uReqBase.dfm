object FReqBase: TFReqBase
  object qryA: TFDQuery
    object qryACODE: TStringField
      FieldName = 'Code'
      Required = True
    end
    object qryANOTE: TStringField
      FieldName = 'Note'
    end
  end
  object dsA: TDataSource
    DataSet = qryA
  end
  object edNote: TDBEdit
    DataField = 'Note'
    DataSource = dsA
  end
end
