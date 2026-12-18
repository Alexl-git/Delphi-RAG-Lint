object frmViewEvents170: TfrmViewEvents170
  Left = 0
  Top = 0
  Caption = 'View events 1.70'
  ClientHeight = 300
  ClientWidth = 600
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 15
  object cxGrid1: TcxGrid
    Left = 0
    Top = 0
    Width = 600
    Height = 300
    Align = alClient
    TabOrder = 0
    object tvOrders: TcxGridDBTableView
      OnKeyDown = tvOrdersKeyDown
      OnMouseLeave = tvOrdersMouseLeave
      OnCellClick = tvOrdersCellClick
      OnSelectionChanged = tvOrdersSelectionChanged
      OnColumnSizeChanged = tvOrdersColumnSizeChanged
      DataController.DataSource = dsOrders
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
      DataController.OnCompare = tvOrdersDataControllerCompare
      Styles.OnGetContentStyle = tvOrdersStylesGetContentStyle
      object tvOrdersQTY: TcxGridDBColumn
        DataBinding.FieldName = 'QTY'
      end
      object tvOrdersNOTE: TcxGridDBColumn
        DataBinding.FieldName = 'NOTE'
      end
    end
    object cxGrid1Level1: TcxGridLevel
      GridView = tvOrders
    end
  end
  object memOrders: TFDMemTable
    FieldDefs = <>
    UpdateOptions.UpdateTableName = 'ORDERS'
    Left = 40
    Top = 200
    object memOrdersQTY: TIntegerField
      FieldName = 'QTY'
    end
    object memOrdersNOTE: TStringField
      FieldName = 'NOTE'
      Size = 40
    end
  end
  object dsOrders: TDataSource
    DataSet = memOrders
    Left = 160
    Top = 200
  end
end
