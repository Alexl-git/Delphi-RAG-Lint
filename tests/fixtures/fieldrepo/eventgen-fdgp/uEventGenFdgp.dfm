object frmEventsFdgp: TfrmEventsFdgp
  Left = 0
  Top = 0
  Caption = 'Grid events FDGP'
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
        Caption = 'Qty'
        DataBinding.FieldName = 'QTY'
        Width = 50
      end
      object fvOrdersPRICE: TFDGPGridColumn
        Caption = 'Price'
        DataBinding.FieldName = 'PRICE'
        OnGetDisplayText = fvOrdersPRICEGetDisplayText
        Width = 60
      end
      object fvOrdersNOTE: TFDGPGridColumn
        Caption = 'Note'
        DataBinding.FieldName = 'NOTE'
      end
      object fvOrdersID: TFDGPGridColumn
        DataBinding.FieldName = 'ID'
      end
    end
    object cxGrid1Level1: TcxGridLevel
      GridView = fvOrders
    end
  end
end
