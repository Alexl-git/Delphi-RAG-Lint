object ShopMain: TShopMain
  Caption = 'Shop'
  ClientHeight = 300
  ClientWidth = 400
  object edTitle: TDBEdit
    Left = 10
    Top = 10
    Width = 150
    DataField = 'TITLE'
    DataSource = ShopData.dsOrders
  end
  object edCustomerTitle: TDBEdit
    Left = 10
    Top = 40
    Width = 150
    DataField = 'TITLE'
    DataSource = ShopData.dsCustomers
  end
  object edMystery: TDBEdit
    Left = 10
    Top = 70
    Width = 150
    DataField = 'TITLE'
    DataSource = ShopData.dsMystery
  end
  object grOrders: TcxGrid
    Left = 10
    Top = 100
    Width = 300
    Height = 150
    object tvOrders: TcxGridDBTableView
      DataController.DataSource = ShopData.dsOrders
      object tvOrdersTITLE: TcxGridDBColumn
        Caption = 'Order'
        DataBinding.FieldName = 'TITLE'
        Width = 120
      end
      object tvOrdersQTY: TcxGridDBColumn
        DataBinding.FieldName = 'QTY'
      end
    end
  end
end
