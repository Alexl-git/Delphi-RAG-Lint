object GridForm: TGridForm
  Left = 0
  Top = 0
  Caption = 'Orders'
  OnCreate = FormCreate
  object OrdersGrid: TDBGrid
    Left = 0
    Top = 0
    DataSource = OrdersSource
  end
  object Orders: TFDQuery
    Left = 8
    Top = 8
  end
  object OrdersSource: TDataSource
    DataSet = Orders
    Left = 40
    Top = 8
  end
  object Hidden: TFDQuery
    Left = 8
    Top = 40
  end
  object HiddenSource: TDataSource
    DataSet = Hidden
    Left = 40
    Top = 40
  end
  object Loose: TFDQuery
    Left = 8
    Top = 72
  end
end
