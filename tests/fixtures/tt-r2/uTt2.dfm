object frmTt2: TfrmTt2
  Left = 0
  Top = 0
  Caption = 'TT-2'
  ClientHeight = 400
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
    Height = 120
    Align = alTop
    TabOrder = 0
    object tvX: TcxGridDBTableView
      DataController.DataSource = dsX
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
      object tvXNAME: TcxGridDBColumn
        Caption = 'Tool'
        DataBinding.FieldName = 'NAME'
        OnGetDisplayText = tvXNAMEGetDisplayText
        Width = 120
      end
      object tvXTOTAL: TcxGridDBColumn
        Caption = 'Total'
        DataBinding.FieldName = 'TOTAL'
        Options.Editing = False
        Width = 70
      end
      object tvXUNITNAME: TcxGridDBColumn
        Caption = 'Unit'
        DataBinding.FieldName = 'UNITNAME'
        Width = 90
      end
    end
    object tvL: TcxGridDBTableView
      DataController.DataSource = dsL
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
      object tvLQTY: TcxGridDBColumn
        DataBinding.FieldName = 'QTY'
        Width = 60
      end
    end
    object cxGrid1Level1: TcxGridLevel
      GridView = tvX
    end
    object cxGrid1Level2: TcxGridLevel
      GridView = tvL
    end
  end
  object cxGrid2: TcxGrid
    Left = 0
    Top = 120
    Width = 600
    Height = 120
    Align = alTop
    TabOrder = 1
    object tvNew: TcxGridDBTableView
      DataController.DataSource = dsX
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
    end
    object tvQry: TcxGridDBTableView
      DataController.DataSource = dsItems
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
      object tvQryQTY: TcxGridDBColumn
        DataBinding.FieldName = 'QTY'
        OnGetDisplayText = tvQryQTYGetDisplayText
        Width = 60
      end
    end
    object tvQry2: TcxGridDBTableView
      DataController.DataSource = dsItems
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
    end
    object cxGrid2Level1: TcxGridLevel
      GridView = tvNew
    end
    object cxGrid2Level2: TcxGridLevel
      GridView = tvQry
    end
    object cxGrid2Level3: TcxGridLevel
      GridView = tvQry2
    end
  end
  object DBGrid1: TDBGrid
    Left = 0
    Top = 240
    Width = 600
    Height = 160
    Align = alClient
    DataSource = dsX
    TabOrder = 2
    TitleFont.Charset = DEFAULT_CHARSET
    TitleFont.Color = clWindowText
    TitleFont.Height = -12
    TitleFont.Name = 'Segoe UI'
    TitleFont.Style = []
  end
  object qryUnits: TFDQuery
    SQL.Strings = (
      'SELECT ID, NAME FROM UNITS')
    Left = 40
    Top = 300
    object qryUnitsID: TIntegerField
      FieldName = 'ID'
    end
    object qryUnitsNAME: TStringField
      FieldName = 'NAME'
      Size = 30
    end
  end
  object qryItems: TFDQuery
    SQL.Strings = (
      'SELECT ID, QTY FROM ITEMS')
    Left = 100
    Top = 300
    object qryItemsID: TIntegerField
      FieldName = 'ID'
    end
    object qryItemsQTY: TIntegerField
      DisplayLabel = 'Quantity'
      FieldName = 'QTY'
    end
  end
  object memX: TFDMemTable
    Left = 160
    Top = 300
    object memXNAME: TStringField
      DisplayLabel = 'Tool name'
      DisplayWidth = 20
      FieldName = 'NAME'
      Size = 40
    end
    object memXQTY: TIntegerField
      FieldName = 'QTY'
    end
    object memXUNITID: TIntegerField
      FieldName = 'UNITID'
    end
    object memXTOTAL: TFloatField
      DisplayLabel = 'Total'
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      DisplayFormat = '0.0'
      Calculated = True
    end
    object memXDOUBLED: TIntegerField
      FieldKind = fkInternalCalc
      FieldName = 'DOUBLED'
    end
    object memXUNITNAME: TStringField
      DisplayLabel = 'Unit'
      FieldKind = fkLookup
      FieldName = 'UNITNAME'
      LookupDataSet = qryUnits
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'UNITID'
      Size = 30
      Lookup = True
    end
    object memXSUMQ: TAggregateField
      FieldName = 'SUMQ'
      Active = True
      Expression = 'SUM(QTY)'
    end
  end
  object dsX: TDataSource
    DataSet = memX
    Left = 220
    Top = 300
  end
  object memL: TFDMemTable
    Left = 340
    Top = 300
    object memLID: TIntegerField
      FieldName = 'ID'
    end
    object memLQTY: TIntegerField
      FieldName = 'QTY'
    end
  end
  object dsL: TDataSource
    DataSet = memL
    Left = 400
    Top = 300
  end
  object dsItems: TDataSource
    DataSet = qryItems
    Left = 280
    Top = 300
  end
end