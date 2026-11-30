object frmPlace: TfrmPlace
  Left = 0
  Top = 0
  Caption = 'Banded and layout write'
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
    object bvOrders: TcxGridDBBandedTableView
      DataController.DataSource = dsOrders
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
      Bands = <
        item
          Caption = 'Order'
          Width = 200
        end>
      object bvOrdersID: TcxGridDBBandedColumn
        Caption = 'Id'
        DataBinding.FieldName = 'ID'
        Width = 40
        Position.BandIndex = 0
        Position.ColIndex = 0
        Position.RowIndex = 0
      end
    end
    object lvOrders: TcxGridDBLayoutView
      DataController.DataSource = dsOrders
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
      object lvOrdersID: TcxGridDBLayoutViewItem
        DataBinding.FieldName = 'ID'
        LayoutItem = lvOrdersLayoutItem1
      end
      object lvOrdersGroup_Root: TdxLayoutGroup
        AlignHorz = ahLeft
        AlignVert = avTop
        CaptionOptions.Text = 'Template Card'
        ButtonOptions.Buttons = <>
        Hidden = True
        ShowBorder = False
        Index = -1
      end
      object lvOrdersGroup1: TdxLayoutGroup
        Parent = lvOrdersGroup_Root
        CaptionOptions.Text = 'Main'
        ButtonOptions.Buttons = <>
        Index = 0
      end
      object lvOrdersLayoutItem1: TcxGridLayoutItem
        Parent = lvOrdersGroup1
        Index = 0
      end
    end
    object cxGrid1Level1: TcxGridLevel
      GridView = bvOrders
    end
    object cxGrid1Level2: TcxGridLevel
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
    object memOrdersNOTE: TStringField
      FieldName = 'NOTE'
      Size = 80
    end
  end
  object dsOrders: TDataSource
    DataSet = memOrders
    Left = 96
    Top = 200
  end
end