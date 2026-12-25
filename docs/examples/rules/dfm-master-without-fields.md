---
rule: dfm-master-without-fields
---

# dfm-master-without-fields

The link is only half there. The table with the order lines shows the lines of all orders, and nobody notices as long as the test data has one order.

## Wrong

```dfm
object OrderModule: TOrderModule
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object OrderLines: TClientDataSet
    MasterSource = OrderSource
  end
end
```

## Right

```dfm
object OrderModule: TOrderModule
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object OrderLines: TClientDataSet
    IndexFieldNames = 'ORDER_ID'
    MasterSource = OrderSource
    MasterFields = 'ID'
  end
end
```
