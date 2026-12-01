object frmOrders: TfrmOrders
  Left = 0
  Top = 0
  Caption = 'Orders'
  ClientHeight = 200
  ClientWidth = 300
  TextHeight = 15
  object FDConnection1: TFDConnection
    Params.Strings = (
      'DriverID=SQLite'
      'Database=:memory:')
    LoginPrompt = False
    Left = 24
    Top = 16
  end
  object qryOrders: TFDQuery
    Connection = FDConnection1
    SQL.Strings = (
      'SELECT * FROM ORDERS')
    Left = 24
    Top = 64
  end
  object tblLookupCUSTOMER: TFDTable
    Connection = FDConnection1
    UpdateOptions.ReadOnly = True
    TableName = 'CUSTOMER'
  end
  object tblLookupORDERLINE: TFDTable
    Connection = FDConnection1
    UpdateOptions.ReadOnly = True
    TableName = 'ORDERLINE'
  end
end
