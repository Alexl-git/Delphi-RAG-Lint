object Orders: TOrders
  Left = 0
  Top = 0
  Caption = 'Orders'
  OnCreate = FormCreate
  OnShow = FormShow
  object qryOrders: TFDQuery
    SQL.Strings = (
      'SELECT ID, UNIT_ID FROM ORDERS')
    object qryOrdersUNITNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'UNITNAME'
      LookupDataSet = dmA.qryUnits
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'UNIT_ID'
      Size = 40
      Lookup = True
    end
  end
end
