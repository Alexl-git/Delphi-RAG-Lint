object frmOrders: TfrmOrders
  Left = 0
  Top = 0
  Caption = 'Orders'
  ClientHeight = 200
  ClientWidth = 300
  TextHeight = 15
  object qryOrders: TFDQuery
    Connection = dmlSystemLookup.FDConnection1
    SQL.Strings = (
      'SELECT * FROM ORDERS')
    Left = 24
    Top = 64
  end
end
