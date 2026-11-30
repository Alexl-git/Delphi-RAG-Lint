object frmGridRead: TfrmGridRead
  Left = 0
  Top = 0
  Caption = 'Grid read fixture'
  ClientHeight = 347
  ClientWidth = 927
  TextHeight = 13
  object Grid: TcxGrid
    Left = 0
    Top = 0
    Width = 598
    Height = 316
    TabOrder = 0
    object tvOrders: TcxGridDBTableView
      DataController.DataSource = dsOrders
      OnCustomDrawCell = tvOrdersCustomDrawCell
      object tvOrdersQTY: TcxGridDBColumn
        Caption = 'Qty'
        DataBinding.FieldName = 'QTY'
        PropertiesClassName = 'TcxCalcEditProperties'
        Properties.DisplayFormat = '0.00'
        Properties.OnChange = tvOrdersQTYPropertiesChange
        OnGetDisplayText = tvOrdersQTYGetDisplayText
        Width = 64
      end
      object tvOrdersNOTE: TcxGridDBColumn
        DataBinding.FieldName = 'NOTE'
      end
      object tvOrdersSTATUS: TcxGridDBColumn
        Caption = 'Status'
        OnGetDisplayText = tvOrdersSTATUSGetDisplayText
        Width = 40
      end
      object tvOrdersIMG: TcxGridDBColumn
        Caption = 'Picture'
        DataBinding.FieldName = 'IMG'
        OnCustomDrawCell = tvOrdersIMGCustomDrawCell
      end
    end
    object tvBanded: TcxGridDBBandedTableView
      DataController.DataSource = dsOrders
      Bands = <
        item
        end>
      object tvBandedQTY: TcxGridDBBandedColumn
        DataBinding.FieldName = 'QTY'
        Position.BandIndex = 0
        Position.ColIndex = 0
        Position.RowIndex = 0
      end
    end
    object GridLevel: TcxGridLevel
      GridView = tvOrders
    end
  end
  object DBGrid1: TDBGrid
    Left = 0
    Top = 320
    Width = 320
    Height = 120
    DataSource = dsOrders
    TabOrder = 1
    Columns = <
      item
        Expanded = False
        FieldName = 'ID'
        Title.Caption = 'Id'
        Width = 40
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'NOTE'
        Title.Caption = 
          'A note title long enough for the IDE to write it on two lines' +
          ', really'
        Visible = True
      end>
  end
  object dsOrders: TDataSource
    DataSet = memOrders
    Left = 40
    Top = 200
  end
  object memOrders: TFDMemTable
    UpdateOptions.UpdateTableName = 'ORDERS'
    Left = 40
    Top = 240
    object memOrdersID: TIntegerField
      FieldName = 'ID'
    end
    object memOrdersQTY: TIntegerField
      FieldName = 'QTY'
    end
    object memOrdersNOTE: TStringField
      FieldName = 'NOTE'
      Size = 80
    end
  end
end