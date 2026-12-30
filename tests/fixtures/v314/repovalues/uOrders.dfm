object frmOrders: TfrmOrders
  Caption = 'Orders'
  OnCreate = FormCreate
  object cbStateBad: TDBComboBox
    DataField = 'STATE'
    DataSource = dsOrders
    Items.Strings = (
      'A'
      'B'
      'X'
      'Y')
  end
  object cbStateGood: TDBComboBox
    DataField = 'STATE'
    DataSource = dsOrders
    Items.Strings = (
      ''
      'A'
      'B')
  end
  object cbStateRead: TDBComboBox
    DataField = 'STATE'
    DataSource = dsOrders
    ReadOnly = True
    Items.Strings = (
      'X')
  end
  object cbKindTranslated: TDBComboBox
    DataField = 'KIND'
    DataSource = dsOrders
    Items.Strings = (
      'Retail'
      'Whole')
  end
  object cbShiftBad: TDBComboBox
    DataField = 'SHIFT'
    DataSource = dsOrders
    Items.Strings = (
      '6 o'#39'clock'
      '7 o'#39'clock')
  end
  object cbNote: TDBComboBox
    DataField = 'NOTE'
    DataSource = dsOrders
    Items.Strings = (
      'X')
  end
  object grdOrders: TcxGrid
    object vwOrders: TcxGridDBTableView
      DataController.DataSource = dsOrders
      object colStateBad: TcxGridDBColumn
        DataBinding.FieldName = 'STATE'
        PropertiesClassName = 'TcxComboBoxProperties'
        Properties.Items.Strings = (
          'A'
          'Q')
      end
      object colStateGood: TcxGridDBColumn
        DataBinding.FieldName = 'STATE'
        PropertiesClassName = 'TcxComboBoxProperties'
        Properties.Items.Strings = (
          'A'
          'C')
      end
      object colPrioBad: TcxGridDBColumn
        DataBinding.FieldName = 'PRIO'
        PropertiesClassName = 'TcxImageComboBoxProperties'
        Properties.Items = <
          item
            Description = 'low'
            ImageIndex = 0
            Value = 1
          end
          item
            Description = 'none'
            Value = 0
          end>
      end
      object colPrioGood: TcxGridDBColumn
        DataBinding.FieldName = 'PRIO'
        PropertiesClassName = 'TcxImageComboBoxProperties'
        Properties.Items = <
          item
            Description = 'low'
            Value = 1
          end
          item
            Description = 'high'
            Value = '3'
          end>
      end
      object colStatusBad: TcxGridDBColumn
        DataBinding.FieldName = 'STATUSCODE'
        PropertiesClassName = 'TcxImageComboBoxProperties'
        Properties.Items = <
          item
            Description = 'lost'
            Value = 8
          end>
      end
      object colStatusFixed: TcxGridDBColumn
        DataBinding.FieldName = 'STATUSCODE'
        PropertiesClassName = 'TcxImageComboBoxProperties'
        Properties.Items = <
          item
            Description = 'lost'
            Value = 8
          end>
        Options.Editing = False
      end
    end
  end
  object qryOrders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT * FROM ORDERS')
    object qryOrdersSTATE: TStringField
      FieldName = 'STATE'
      Size = 1
    end
    object qryOrdersKIND: TStringField
      FieldName = 'KIND'
      OnSetText = qryOrdersKINDSetText
      Size = 10
    end
  end
  object dsOrders: TDataSource
    DataSet = qryOrders
  end
  object updBad: TFDUpdateSQL
    InsertSQL.Strings = (
      'INSERT INTO ORDERS'
      '(ID, STATE, KIND)'
      'VALUES (:NEW_ID, '#39'N'#39', :NEW_KIND)')
    ModifySQL.Strings = (
      'UPDATE ORDERS'
      'SET STATE = :NEW_STATE, TOTAL = :NEW_TOTAL'
      'WHERE ID = :OLD_ID')
  end
  object updGood: TFDUpdateSQL
    InsertSQL.Strings = (
      'INSERT INTO ORDERS (ID, STATE, KIND)'
      'VALUES (:NEW_ID, '#39'A'#39', :NEW_KIND)')
  end
  object cmdBad: TFDCommand
    CommandText.Strings = (
      'UPDATE ORDERS SET PRIO = 5, OWNER = NULL WHERE ID = :ID')
  end
end