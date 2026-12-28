object DataForm: TDataForm
  Caption = 'Data'
  object Orders: TClientDataSet
    object OrdersNAME: TStringField
      FieldName = 'NAME'
    end
    object OrdersDAY: TDateTimeField
      FieldName = 'DAY'
    end
    object OrdersDONE: TBooleanField
      FieldName = 'DONE'
    end
    object OrdersAMOUNT: TFloatField
      FieldName = 'AMOUNT'
    end
  end
  object Free: TClientDataSet
  end
  object Built: TClientDataSet
    object BuiltNAME: TStringField
      FieldName = 'NAME'
    end
  end
end
