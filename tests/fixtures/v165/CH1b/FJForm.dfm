object FJForm: TFJForm
  Left = 0
  Top = 0
  Caption = 'Orders'
  ClientHeight = 300
  ClientWidth = 500
  object lblStatus: TLabel
    Left = 8
    Top = 8
    Width = 40
    Height = 13
  end
  object edtStatus: TDBEdit
    Left = 8
    Top = 32
    Width = 121
    Height = 21
    DataField = 'STATUS'
    DataSource = FJData.dsOrders
    TabOrder = 0
  end
  object edtCustStatus: TDBEdit
    Left = 8
    Top = 64
    Width = 121
    Height = 21
    DataField = 'STATUS'
    DataSource = FJData.dsCust
    TabOrder = 1
  end
  object edtLoose: TDBEdit
    Left = 8
    Top = 96
    Width = 121
    Height = 21
    DataField = 'STATUS'
    DataSource = dsNowhere
    TabOrder = 2
  end
  object btnClose: TButton
    Left = 8
    Top = 128
    Width = 75
    Height = 25
    Caption = 'Close'
    OnClick = btnCloseClick
    TabOrder = 3
  end
  object grdOrders: TcxGrid
    Left = 160
    Top = 8
    Width = 320
    Height = 200
    TabOrder = 4
    object tvOrders: TcxGridDBTableView
      DataController.DataSource = FJData.dsOrders
      object colStatus: TcxGridDBColumn
        DataBinding.FieldName = 'STATUS'
      end
    end
    object lvOrders: TcxGridLevel
      GridView = tvOrders
    end
  end
end