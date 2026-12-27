object FReqView: TFReqView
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
  object grd: TDBGrid
    DataSource = dsA
    Columns = <
      item
        FieldName = 'Note'
      end>
  end
end
