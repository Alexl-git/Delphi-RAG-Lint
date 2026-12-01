object frmEvents: TfrmEvents
  Left = 0
  Top = 0
  Caption = 'Grid events'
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
    Height = 150
    Align = alTop
    TabOrder = 0
    object tvOrders: TcxGridDBTableView
      DataController.DataSource = dsOrders
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
      object tvOrdersQTY: TcxGridDBColumn
        Caption = 'Qty'
        DataBinding.FieldName = 'QTY'
        Width = 50
      end
      object tvOrdersPRICE: TcxGridDBColumn
        Caption = 'Price'
        DataBinding.FieldName = 'PRICE'
        OnGetDisplayText = tvOrdersPRICEGetDisplayText
        Width = 60
      end
      object tvOrdersNOTE: TcxGridDBColumn
        Caption = 'Note'
        DataBinding.FieldName = 'NOTE'
      end
      object tvOrdersID: TcxGridDBColumn
        DataBinding.FieldName = 'ID'
      end
    end
    object cxGrid1Level1: TcxGridLevel
      GridView = tvOrders
    end
  end
  object cxGrid2: TcxGrid
    Left = 0
    Top = 150
    Width = 600
    Height = 150
    Align = alClient
    TabOrder = 1
    object bvOrders: TcxGridDBBandedTableView
      DataController.DataSource = dsOrders
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
      Bands = <
        item
        end>
      object bvOrdersQTY: TcxGridDBBandedColumn
        DataBinding.FieldName = 'QTY'
        Position.BandIndex = 0
        Position.ColIndex = 0
        Position.RowIndex = 0
      end
    end
    object cxGrid2Level1: TcxGridLevel
      GridView = bvOrders
    end
  end
  object cxGrid3: TcxGrid
    Left = 0
    Top = 200
    Width = 600
    Height = 100
    Align = alBottom
    TabOrder = 2
    object lvOrders: TcxGridDBLayoutView
      DataController.DataSource = dsOrders
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
      object lvOrdersQTY: TcxGridDBLayoutViewItem
        DataBinding.FieldName = 'QTY'
        LayoutItem = lvOrdersLayoutItem1
      end
      object lvOrdersNOTE: TcxGridDBLayoutViewItem
        DataBinding.FieldName = 'NOTE'
        LayoutItem = lvOrdersLayoutItem2
      end
      object lvOrdersGroup_Root: TdxLayoutGroup
        AlignHorz = ahLeft
        AlignVert = avTop
        CaptionOptions.Text = 'Template Card'
        Hidden = True
        ShowBorder = False
        Index = -1
      end
      object lvOrdersGroup1: TdxLayoutGroup
        Parent = lvOrdersGroup_Root
        CaptionOptions.Text = 'Main'
        Index = 0
      end
      object lvOrdersAutoCreatedGroup1: TdxLayoutAutoCreatedGroup
        Parent = lvOrdersGroup1
        LayoutDirection = ldHorizontal
        Index = 0
      end
      object lvOrdersLayoutItem1: TcxGridLayoutItem
        Parent = lvOrdersAutoCreatedGroup1
        Index = 0
      end
      object lvOrdersLayoutItem2: TcxGridLayoutItem
        Parent = lvOrdersGroup1
        Index = 1
      end
    end
    object cxGrid3Level1: TcxGridLevel
      GridView = lvOrders
    end
  end
  object memOrders: TFDMemTable
    FieldDefs = <>
    UpdateOptions.UpdateTableName = 'ORDERS'
    Left = 40
    Top = 200
    object memOrdersID: TIntegerField
      FieldName = 'ID'
    end
    object memOrdersQTY: TIntegerField
      FieldName = 'QTY'
    end
    object memOrdersPRICE: TFloatField
      FieldName = 'PRICE'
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