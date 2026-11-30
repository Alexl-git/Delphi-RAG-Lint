object frmGridViews: TfrmGridViews
  Left = 0
  Top = 0
  Caption = 'Banded and layout view fixture'
  ClientHeight = 347
  ClientWidth = 927
  TextHeight = 13
  object Grid: TcxGrid
    Left = 0
    Top = 0
    Width = 598
    Height = 316
    TabOrder = 0
    object bvOrders: TcxGridDBBandedTableView
      DataController.DataSource = dsOrders
      OptionsView.ColumnAutoWidth = True
      Bands = <
        item
          Caption = 'Order'
          Width = 300
        end
        item
          Caption = 'Amounts'
          Options.Moving = False
        end
        item
          Caption = 'Detail'
          Position.BandIndex = 1
          Position.ColIndex = 0
        end>
      object bvOrdersID: TcxGridDBBandedColumn
        Caption = 'Id'
        DataBinding.FieldName = 'ID'
        Width = 40
        Position.BandIndex = 0
        Position.ColIndex = 0
        Position.RowIndex = 0
      end
      object bvOrdersQTY: TcxGridDBBandedColumn
        DataBinding.FieldName = 'QTY'
        PropertiesClassName = 'TcxCalcEditProperties'
        Properties.DisplayFormat = '0.00'
        Position.BandIndex = 2
        Position.ColIndex = 1
        Position.LineCount = 2
        Position.RowIndex = 0
      end
      object bvOrdersNOTE: TcxGridDBBandedColumn
        DataBinding.FieldName = 'NOTE'
        OnGetCellHint = bvOrdersNOTEGetCellHint
        Position.BandIndex = 0
        Position.ColIndex = 0
        Position.RowIndex = 1
      end
    end
    object lvOrders: TcxGridDBLayoutView
      DataController.DataSource = dsOrders
      OptionsView.ViewMode = lvvmSingleRow
      object lvOrdersID: TcxGridDBLayoutViewItem
        DataBinding.FieldName = 'ID'
        Visible = False
        LayoutItem = lvOrdersLayoutItem1
      end
      object lvOrdersQTY: TcxGridDBLayoutViewItem
        Caption = 'Quantity'
        DataBinding.FieldName = 'QTY'
        PropertiesClassName = 'TcxCalcEditProperties'
        LayoutItem = lvOrdersLayoutItem2
      end
      object lvOrdersNOTE: TcxGridDBLayoutViewItem
        DataBinding.FieldName = 'NOTE'
        LayoutItem = lvOrdersLayoutItem3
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
        LayoutDirection = ldHorizontal
        SizeOptions.Width = 250
        Index = 0
      end
      object lvOrdersLayoutItem1: TcxGridLayoutItem
        Index = -1
      end
      object lvOrdersLayoutItem2: TcxGridLayoutItem
        Parent = lvOrdersGroup1
        AlignHorz = ahClient
        SizeOptions.Width = 120
        Index = 0
      end
      object lvOrdersLayoutItem3: TcxGridLayoutItem
        Parent = lvOrdersGroup_Root
        Index = 1
      end
    end
    object GridLevel: TcxGridLevel
      GridView = bvOrders
    end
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
