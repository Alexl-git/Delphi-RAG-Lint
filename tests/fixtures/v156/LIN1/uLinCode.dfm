object fLinCode: TfLinCode
  Left = 0
  Top = 0
  Caption = 'fLinCode'
  ClientHeight = 200
  ClientWidth = 300
  object tblOrders: TFDQuery
    SQL.Strings = (
      'SELECT ID, Z FROM ORDERS')
    Left = 24
    Top = 24
    object tblOrdersZ: TFloatField
      FieldName = 'Z'
    end
  end
end