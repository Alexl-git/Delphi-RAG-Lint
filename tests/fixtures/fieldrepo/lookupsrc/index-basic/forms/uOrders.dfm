object Orders: TOrders
  Left = 0
  Top = 0
  OnCreate = FormCreate
  OnShow = FormShow
  object qryOrders: TFDQuery
    SQL.Strings = (
      'SELECT ID, UNIT_ID FROM ORDERS')
    Left = 8
    Top = 8
    object qryOrdersUNITNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'UNITNAME'
      LookupDataSet = dmMain.qryUnits
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'UNIT_ID'
      Size = 40
      Lookup = True
    end
  end
  object qryLocal: TFDQuery
    BeforeOpen = qryLocalBeforeOpen
    SQL.Strings = (
      'SELECT ID, NAME FROM UNITS')
    Left = 8
    Top = 56
  end
end