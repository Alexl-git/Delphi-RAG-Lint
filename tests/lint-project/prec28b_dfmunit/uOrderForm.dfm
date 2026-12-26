object OrderForm: TOrderForm
  Caption = 'Orders'
  object OrderSource: TDataSource
    DataSet = OrderModule.Orders
  end
end
