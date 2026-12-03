object FDMForm: TFDMForm
  Caption = 'Orders'
  ClientHeight = 400
  ClientWidth = 600
  object edtStatus: TDBEdit
    Left = 8
    Top = 8
    DataField = 'STATUSID'
    DataSource = FDMData.dsOrders
  end
  object grdLines: TDBGrid
    Left = 8
    Top = 40
    DataSource = FDMData.dsLines
  end
  object grdLocal: TcxGrid
    Left = 8
    Top = 200
    object grdLocalView: TcxGridDBTableView
      DataController.DataSource = dsLocal
      object grdLocalViewCUSTID: TcxGridDBColumn
        DataBinding.FieldName = 'CUSTID'
      end
      object grdLocalViewCUSTNAME: TcxGridDBColumn
        DataBinding.FieldName = 'CUSTNAME'
      end
    end
    object grdLocalLevel: TcxGridLevel
      GridView = grdLocalView
    end
  end
  object cboCust: TDBLookupComboBox
    Left = 8
    Top = 160
    DataField = 'CUSTID'
    DataSource = dsLocal
    KeyField = 'CUSTID'
    ListField = 'CUSTNAME'
    ListSource = dsPick
  end
  object mtLocal: TFDMemTable
    Left = 300
    Top = 8
  end
  object dsLocal: TDataSource
    DataSet = mtLocal
    Left = 300
    Top = 60
  end
  object qryPick: TFDQuery
    SQL.Strings = (
      'SELECT C.CUSTID, C.CUSTNAME'
      '  FROM CUSTOMERS C')
    Left = 380
    Top = 8
  end
  object dsPick: TDataSource
    DataSet = qryPick
    Left = 380
    Top = 60
  end
end