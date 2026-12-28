object frmOrders: TfrmOrders
  Left = 0
  Top = 0
  Caption = 'Orders'
  ClientHeight = 160
  ClientWidth = 360
  OnCreate = FormCreate
  TextHeight = 13
  object edtStreet: TDBEdit
    Left = 80
    Top = 16
    Width = 250
    Height = 21
    DataField = 'STREET'
    DataSource = dsOrders
    TabOrder = 0
  end
  object edtNote: TDBEdit
    Left = 80
    Top = 48
    Width = 250
    Height = 21
    DataField = 'NOTE'
    DataSource = dsNotes
    TabOrder = 1
  end
  object cnnBook: TFDConnection
    Params.Strings = (
      'ConnectionDef=OrderBook')
    Left = 24
    Top = 96
  end
  object qryOrders: TFDQuery
    AfterPost = qryOrdersAfterPost
    CachedUpdates = True
    Connection = cnnBook
    SQL.Strings = (
      'SELECT ID, STREET FROM ORDERS')
    Left = 88
    Top = 96
  end
  object dsOrders: TDataSource
    DataSet = qryOrders
    Left = 152
    Top = 96
  end
  object tblNotes: TFDTable
    Connection = cnnBook
    TableName = 'NOTES'
    Left = 216
    Top = 96
  end
  object dsNotes: TDataSource
    DataSet = tblNotes
    Left = 280
    Top = 96
  end
end
