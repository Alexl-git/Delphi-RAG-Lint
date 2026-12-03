object frmCust: TfrmCust
  Left = 0
  Top = 0
  Caption = 'Customers'
  ClientHeight = 300
  ClientWidth = 400
  object qryCust: TFDQuery
    UpdateOptions.UpdateTableName = 'CUSTOMER'
    SQL.Strings = (
      'SELECT ID, NAME, CITY_ID FROM CUSTOMER')
    Left = 8
    Top = 8
    object qryCustID: TIntegerField
      DisplayLabel = 'Identifier'
      FieldName = 'ID'
      Required = True
    end
    object qryCustNAME: TStringField
      DisplayLabel = 'Cust no'
      FieldName = 'NAME'
      Size = 20
    end
    object qryCustCODE: TStringField
      DisplayLabel = 'Kode'
      FieldName = 'CODE'
      Size = 10
    end
    object qryCustREGION: TStringField
      DisplayLabel = 'Sales region'
      FieldName = 'REGION'
      Required = True
      Size = 20
    end
    object qryCustGONE: TStringField
      FieldName = 'GONE'
      Size = 10
    end
    object qryCustCALCX: TStringField
      FieldKind = fkCalculated
      FieldName = 'CALCX'
      Size = 10
    end
    object qryCustCITYNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'CITYNAME'
      LookupDataSet = qryCity
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CITY_ID'
      Size = 30
      Lookup = True
    end
  end
  object qryCity: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM CITY')
    Left = 40
    Top = 8
  end
  object qryOrders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'SELECT O.* FROM ORDERS O JOIN CUSTOMER C ON C.ID = O.CUST_ID')
    Left = 72
    Top = 8
    object qryOrdersORDER_NO: TIntegerField
      FieldName = 'ORDER_NO'
      Required = True
    end
  end
  object dsOrders: TDataSource
    DataSet = qryOrders
    Left = 104
    Top = 8
  end
  object qryInv: TFDQuery
    SQL.Strings = (
      'SELECT * FROM INVOICE')
    Left = 136
    Top = 8
    object qryInvCUSTNAME: TStringField
      FieldKind = fkLookup
      FieldName = 'CUSTNAME'
      LookupDataSet = qryCust
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CUST_ID'
      Lookup = True
    end
    object qryInvAMOUNT: TFloatField
      FieldName = 'AMOUNT'
    end
  end
  object qryBad: TFDQuery
    UpdateOptions.UpdateTableName = 'CUSTOMER'
    Left = 168
    Top = 8
  end
  object dsBad: TDataSource
    DataSet = qryBad
    Left = 200
    Top = 8
  end
  object qryFree: TFDQuery
    Left = 232
    Top = 8
    object qryFreeX: TStringField
      FieldName = 'X'
    end
  end
  object dsExt: TDataSource
    DataSet = dmOther.qryExt
    Left = 264
    Top = 8
  end
  object cxGrid1: TcxGrid
    Left = 0
    Top = 60
    Width = 400
    Height = 240
    object cxGrid1DBTableView1: TcxGridDBTableView
      DataController.DataSource = dsOrders
      object cxGrid1DBTableView1ORDER_NO: TcxGridDBColumn
        Caption = 'Order'
        DataBinding.FieldName = 'ORDER_NO'
      end
      object cxGrid1DBTableView1NEWCOL: TcxGridDBColumn
        DataBinding.FieldName = 'NEWCOL'
      end
      object cxGrid1DBTableView1NOTAB: TcxGridDBColumn
        DataBinding.FieldName = 'NOTAB'
      end
      object cxGrid1DBTableView1QTY: TcxGridDBColumn
        Caption = 'Quantity'
        DataBinding.FieldName = 'QTY'
      end
      object cxGrid1DBTableView1REF: TcxGridDBColumn
        DataBinding.FieldName = 'REF'
        Properties.MaxLength = 10
      end
      object cxGrid1DBTableView1REFOK: TcxGridDBColumn
        DataBinding.FieldName = 'REFOK'
        Properties.MaxLength = 12
      end
    end
    object cxGrid1DBTableView2: TcxGridDBTableView
      DataController.DataSource = dsBad
      object cxGrid1DBTableView2BADCOL: TcxGridDBColumn
        DataBinding.FieldName = 'BADCOL'
      end
    end
    object cxGrid1DBTableView3: TcxGridDBTableView
      DataController.DataSource = dsExt
      object cxGrid1DBTableView3EXTCOL: TcxGridDBColumn
        DataBinding.FieldName = 'EXTCOL'
      end
    end
  end
end
