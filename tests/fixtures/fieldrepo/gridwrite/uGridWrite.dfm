object frmWrite: TfrmWrite
  Left = 0
  Top = 0
  Caption = 'Grid write'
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
        Caption = 'Quantity'
        DataBinding.FieldName = 'QTY'
        PropertiesClassName = 'TcxSpinEditProperties'
        Width = 64
      end
    end
    object cxGrid1Level1: TcxGridLevel
      GridView = tvOrders
    end
  end
  object DBGrid1: TDBGrid
    Left = 0
    Top = 150
    Width = 600
    Height = 150
    Align = alClient
    DataSource = dsOrders
    TabOrder = 1
    TitleFont.Charset = DEFAULT_CHARSET
    TitleFont.Color = clWindowText
    TitleFont.Height = -12
    TitleFont.Name = 'Segoe UI'
    TitleFont.Style = []
    Columns = <
      item
        Expanded = False
        FieldName = 'ID'
        Width = 40
        Visible = True
      end>
  end
  object DBGrid2: TDBGrid
    Left = 0
    Top = 250
    Width = 600
    Height = 50
    DataSource = dsOrders
    TabOrder = 2
    TitleFont.Charset = DEFAULT_CHARSET
    TitleFont.Color = clWindowText
    TitleFont.Height = -12
    TitleFont.Name = 'Segoe UI'
    TitleFont.Style = []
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
    object memOrdersTOTAL: TFloatField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      Calculated = True
    end
    object memOrdersSTATUS_ID: TIntegerField
      FieldName = 'STATUS_ID'
    end
    object memOrdersSTATUS_NAME: TStringField
      FieldKind = fkLookup
      FieldName = 'STATUS_NAME'
      LookupDataSet = memStatus
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'STATUS_ID'
      Size = 20
      Lookup = True
    end
  end
  object memStatus: TFDMemTable
    FieldDefs = <>
    Left = 100
    Top = 200
    object memStatusID: TIntegerField
      FieldName = 'ID'
    end
    object memStatusNAME: TStringField
      FieldName = 'NAME'
    end
  end
  object dsOrders: TDataSource
    DataSet = memOrders
    Left = 160
    Top = 200
  end
end
