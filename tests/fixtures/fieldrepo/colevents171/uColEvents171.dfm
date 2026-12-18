object frmColEvents171: TfrmColEvents171
  Left = 0
  Top = 0
  Caption = 'Column events 1.71'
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
        DataBinding.FieldName = 'QTY'
        OnCustomDrawGroupSummaryCell = tvOrdersQTYCustomDrawGroupSummaryCell
        OnCustomDrawHeader = tvOrdersQTYCustomDrawHeader
        OnGetCellHint = tvOrdersQTYGetCellHint
        OnGetDataText = tvOrdersQTYGetDataText
        OnGetDisplayText = tvOrdersQTYGetDisplayText
        OnGetFilterDisplayText = tvOrdersQTYGetFilterDisplayText
        OnGetProperties = tvOrdersQTYGetProperties
      end
      object tvOrdersNOTE: TcxGridDBColumn
        DataBinding.FieldName = 'NOTE'
        PropertiesClassName = 'TcxButtonEditProperties'
        Properties.Buttons = <
          item
            Default = True
            Kind = bkEllipsis
          end>
        Properties.OnButtonClick = tvOrdersNOTEPropertiesButtonClick
        Properties.OnChange = tvOrdersNOTEPropertiesChange
        Properties.OnEditValueChanged = tvOrdersNOTEPropertiesEditValueChanged
        Properties.OnValidate = tvOrdersNOTEPropertiesValidate
      end
      object tvOrdersCODE: TcxGridDBColumn
        DataBinding.FieldName = 'CODE'
        PropertiesClassName = 'TcxPopupEditProperties'
        Properties.OnCloseUp = tvOrdersCODEPropertiesCloseUp
        Properties.OnInitPopup = tvOrdersCODEPropertiesInitPopup
        Properties.OnPopup = tvOrdersCODEPropertiesPopup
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
        OnGetCellHint = bvOrdersQTYGetCellHint
        OnGetDisplayText = bvOrdersQTYGetDisplayText
        Position.BandIndex = 0
        Position.ColIndex = 0
        Position.RowIndex = 0
      end
    end
    object cxGrid2Level1: TcxGridLevel
      GridView = bvOrders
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
    object memOrdersCODE: TStringField
      FieldName = 'CODE'
      Size = 10
    end
  end
  object dsOrders: TDataSource
    DataSet = memOrders
    Left = 160
    Top = 200
  end
end
