object dmEvents: TdmEvents
  Height = 200
  Width = 300
  object qryOrders: TFDQuery
    SQL.Strings = (
      'SELECT ID, NOTE, REGION, CUST_CODE'
      'FROM ORDERS')
    object qryOrdersID: TLargeintField
      FieldName = 'ID'
    end
    object qryOrdersNOTE: TStringField
      FieldName = 'NOTE'
      OnGetText = qryOrdersNOTEGetText
      Size = 80
    end
    object qryOrdersREGION: TStringField
      FieldName = 'REGION'
      OnValidate = qryOrdersREGIONValidate
      Size = 40
    end
    object qryOrdersCUST_CODE: TStringField
      FieldName = 'CUST_CODE'
      OnChange = qryOrdersCUST_CODEChange
      Size = 10
    end
  end
end