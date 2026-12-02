object frmFdgp: TfrmFdgp
  Left = 0
  Top = 0
  Caption = 'Grid write FDGP'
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
    object fvOrders: TFDGPGridTableView
      DataController.KeyFieldNames = 'ID'
      DataController.Summary.DefaultGroupSummaryItems = <>
      DataController.Summary.FooterSummaryItems = <>
      DataController.Summary.SummaryGroups = <>
      DescribeSource = 'MicroniteTable'
      DescribeKey = 'TABLE=orders|BLOBS=0|WHERE='
      object fvOrdersQTY: TFDGPGridColumn
        Caption = 'Quantity'
        DataBinding.FieldName = 'QTY'
        PropertiesClassName = 'TcxSpinEditProperties'
        Width = 64
      end
    end
    object cxGrid1Level1: TcxGridLevel
      GridView = fvOrders
    end
  end
end
