---
rule: repo-update-table-drift
scope: project
no-compile: the grid is a DevExpress component
---

# repo-update-table-drift

The grid shows orders, but the query writes its changes into another table.

## Wrong

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'OFFERS'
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
DL_FIELDS_INFO: TABLE_NAME=OFFERS, FIELD_NAME=CODE, FIELD_KIND=1
DL_GRID_COLUMNS: FORM_NAME=OrderForm, VIEW_NAME=View, COLUMN_NAME=ViewCODE, TABLE_NAME=ORDERS, FIELD_NAME=CODE, COLUMN_INDEX=0
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=CODE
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
DL_FIELDS_INFO: TABLE_NAME=OFFERS, FIELD_NAME=CODE, FIELD_KIND=1
DL_GRID_COLUMNS: FORM_NAME=OrderForm, VIEW_NAME=View, COLUMN_NAME=ViewCODE, TABLE_NAME=ORDERS, FIELD_NAME=CODE, COLUMN_INDEX=0
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=CODE
```
