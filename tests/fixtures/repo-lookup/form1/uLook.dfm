object frmLook: TfrmLook
  Left = 0
  Top = 0
  Caption = 'Lookups'
  object qryCust: TFDQuery
    UpdateOptions.UpdateTableName = 'CUSTOMER'
  end
  object qryStat: TFDQuery
    UpdateOptions.UpdateTableName = 'STATUS'
  end
  object qryOrd: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object qryOrdCUSTNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'CUSTNAME'
      LookupDataSet = qryCust
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CUST_ID'
      Lookup = True
    end
    object qryOrdSTATA: TStringField
      FieldKind = fkLookup
      FieldName = 'STATA'
      LookupDataSet = qryStat
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'STAT_ID'
      Lookup = True
    end
    object qryOrdSTATB: TStringField
      FieldKind = fkLookup
      FieldName = 'STATB'
      LookupDataSet = qryStat
      LookupKeyFields = 'CODE'
      LookupResultField = 'NAME'
      KeyFields = 'STATUS_ID'
      Lookup = True
    end
    object qryOrdSTATC: TStringField
      FieldKind = fkLookup
      FieldName = 'STATC'
      LookupDataSet = qryStat
      LookupKeyFields = 'ID'
      LookupResultField = 'TITLE'
      KeyFields = 'STATUS_ID'
      Lookup = True
    end
    object qryOrdGONE: TStringField
      FieldKind = fkLookup
      FieldName = 'GONE'
      LookupDataSet = qryCust
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CUST_ID'
      Lookup = True
    end
    object qryOrdMULTI: TStringField
      FieldKind = fkLookup
      FieldName = 'MULTI'
      LookupDataSet = qryCust
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'a_id; B_ID'
      Lookup = True
    end
    object qryOrdEXC: TStringField
      FieldKind = fkLookup
      FieldName = 'EXC'
      LookupDataSet = qryCust
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'X_ID'
      Lookup = True
    end
    object qryOrdNOSRC: TStringField
      FieldKind = fkLookup
      FieldName = 'NOSRC'
      LookupDataSet = qryCust
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      Lookup = True
    end
    object qryOrdPLAIN: TStringField
      FieldKind = fkLookup
      FieldName = 'PLAIN'
      LookupDataSet = qryCust
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'Q'
      Lookup = True
    end
    object qryOrdEMPTYSRC: TStringField
      FieldKind = fkLookup
      FieldName = 'EMPTYSRC'
      LookupDataSet = qryCust
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'K'
      Lookup = True
    end
    object qryOrdDMQ: TStringField
      FieldKind = fkLookup
      FieldName = 'DMQ'
      LookupDataSet = qryCust
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CUST_ID'
      Lookup = True
    end
  end
end
