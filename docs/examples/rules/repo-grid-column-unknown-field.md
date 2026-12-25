---
rule: repo-grid-column-unknown-field
scope: project
no-compile: the grid is a DevExpress component
---

# repo-grid-column-unknown-field

The column is bound to a field that the table does not have. It stays empty, without any message.

## Wrong

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object Grid: TcxGrid
    object View: TcxGridDBTableView
      DataController.DataSource = OrderSource
      object ViewCODE: TcxGridDBColumn
        DataBinding.FieldName = 'KODE'
      end
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1
```

## Right

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object Grid: TcxGrid
    object View: TcxGridDBTableView
      DataController.DataSource = OrderSource
      object ViewCODE: TcxGridDBColumn
        DataBinding.FieldName = 'CODE'
      end
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1
```
