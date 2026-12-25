object fmNested: TfmNested
  Caption = 'Orders'
  object dsOrders: TDataSource
    DataSet = tblOrders
  end
  object tblOrders: TFDTable
    object tblOrdersNote: TBlobField
      FieldName = 'Note'
    end
    object tblOrdersName: TStringField
      FieldName = 'Name'
      Required = True
    end
    object tblOrdersId: TIntegerField
      FieldName = 'Id'
      Required = True
    end
    object tblOrdersOwner: TStringField
      FieldName = 'Owner'
      Required = True
    end
  end
  object tblIdle: TFDTable
    object tblIdleKey: TStringField
      FieldName = 'Key'
      Required = True
    end
  end
  object edName: TDBEdit
    DataSource = dsOrders
    DataField = 'Name'
  end
  object edId: TDBEdit
    DataSource = dsOrders
    DataField = 'Id'
  end
  object imNote: TDBImage
    DataSource = dsOrders
    DataField = 'Note'
  end
  object pnl: TPanel
    object lbText: TLabel
      Caption = 'Note'
    end
    object edNote: TDBEdit
      DataSource = dsOrders
      DataField = 'Note'
    end
  end
end
