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
  object mtOrders: TFDMemTable
    AfterPost = mtOrdersAfterPost
    CachedUpdates = True
    Left = 88
    Top = 96
  end
  object dsOrders: TDataSource
    DataSet = mtOrders
    Left = 152
    Top = 96
  end
end
