---
rule: repo-derived-field-editable
scope: project
no-compile: the grid is a DevExpress component
---

# repo-derived-field-editable

The total is calculated. The user can type into the column, and what he typed is gone with the next refresh.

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
      object ViewTOTAL: TcxGridDBColumn
        DataBinding.FieldName = 'TOTAL'
      end
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=2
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
      object ViewTOTAL: TcxGridDBColumn
        DataBinding.FieldName = 'TOTAL'
        Options.Editing = False
      end
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=2
```
