---
rule: dfm-circular-datasource
---

# dfm-circular-datasource

The orders wait for the customers, and the customers for the orders. Opening the form raises "circular data link", or the tables follow each other without end.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Customers: TClientDataSet
    MasterSource = OrderSource
    MasterFields = 'CUSTOMER_ID'
  end
  object CustomerSource: TDataSource
    DataSet = Customers
  end
  object Orders: TClientDataSet
    MasterSource = CustomerSource
    MasterFields = 'ID'
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
end
```

## Right

```dfm
object OrderModule: TOrderModule
  object Customers: TClientDataSet
  end
  object CustomerSource: TDataSource
    DataSet = Customers
  end
  object Orders: TClientDataSet
    MasterSource = CustomerSource
    MasterFields = 'ID'
  end
end
```
