object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'Order Desk'
  ClientHeight = 480
  ClientWidth = 760
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Menu = mnuMain
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object splCustomers: TSplitter
    Left = 240
    Top = 41
    Height = 420
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 0
    Width = 760
    Height = 41
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object btnNewOrder: TButton
      Left = 8
      Top = 8
      Width = 90
      Height = 25
      Caption = 'New order'
      TabOrder = 0
      OnClick = btnNewOrderClick
    end
    object btnEditOrder: TButton
      Left = 104
      Top = 8
      Width = 90
      Height = 25
      Caption = 'Edit order'
      TabOrder = 1
      OnClick = btnEditOrderClick
    end
    object btnDeleteOrder: TButton
      Left = 200
      Top = 8
      Width = 90
      Height = 25
      Caption = 'Delete order'
      TabOrder = 2
      OnClick = btnDeleteOrderClick
    end
    object btnReport: TButton
      Left = 296
      Top = 8
      Width = 90
      Height = 25
      Caption = 'Report'
      TabOrder = 3
      OnClick = btnReportClick
    end
    object btnPrint: TButton
      Left = 392
      Top = 8
      Width = 90
      Height = 25
      Caption = 'Print'
      TabOrder = 4
      OnClick = btnPrintClick
    end
  end
  object lstCustomers: TListBox
    Left = 0
    Top = 41
    Width = 240
    Height = 420
    Align = alLeft
    ItemHeight = 15
    TabOrder = 1
    OnClick = lstCustomersClick
  end
  object lvOrders: TListView
    Left = 243
    Top = 41
    Width = 517
    Height = 420
    Align = alClient
    Columns = <
      item
        Caption = 'Order'
        Width = 70
      end
      item
        Caption = 'Date'
        Width = 110
      end
      item
        Alignment = taRightJustify
        Caption = 'Amount'
        Width = 110
      end
      item
        Caption = 'State'
        Width = 80
      end>
    ReadOnly = True
    RowSelect = True
    TabOrder = 2
    ViewStyle = vsReport
    OnDblClick = lvOrdersDblClick
  end
  object barStatus: TStatusBar
    Left = 0
    Top = 461
    Width = 760
    Height = 19
    Panels = <>
    SimplePanel = True
  end
  object mnuMain: TMainMenu
    Left = 536
    Top = 8
    object mnuFile: TMenuItem
      Caption = '&File'
      object mnuSave: TMenuItem
        Caption = '&Save'
        ShortCut = 16467
        OnClick = mnuSaveClick
      end
      object mnuExport: TMenuItem
        Caption = '&Export orders as SQL...'
        OnClick = mnuExportClick
      end
      object mnuFileLine: TMenuItem
        Caption = '-'
      end
      object mnuExit: TMenuItem
        Caption = 'E&xit'
        OnClick = mnuExitClick
      end
    end
    object mnuCustomers: TMenuItem
      Caption = '&Customers'
      object mnuNewCustomer: TMenuItem
        Caption = '&New...'
        OnClick = mnuNewCustomerClick
      end
      object mnuEditCustomer: TMenuItem
        Caption = '&Edit...'
        OnClick = mnuEditCustomerClick
      end
      object mnuDeleteCustomer: TMenuItem
        Caption = '&Delete...'
        OnClick = mnuDeleteCustomerClick
      end
    end
    object mnuOrders: TMenuItem
      Caption = '&Orders'
      object mnuNewOrder: TMenuItem
        Caption = '&New...'
        OnClick = btnNewOrderClick
      end
      object mnuEditOrder: TMenuItem
        Caption = '&Edit...'
        OnClick = btnEditOrderClick
      end
      object mnuDeleteOrder: TMenuItem
        Caption = '&Delete...'
        OnClick = btnDeleteOrderClick
      end
    end
    object mnuReports: TMenuItem
      Caption = '&Reports'
      object mnuSalesReport: TMenuItem
        Caption = '&Sales report...'
        OnClick = btnReportClick
      end
      object mnuPrint: TMenuItem
        Caption = '&Print'
        OnClick = btnPrintClick
      end
    end
    object mnuTools: TMenuItem
      Caption = '&Tools'
      object mnuSettings: TMenuItem
        Caption = '&Settings...'
        OnClick = mnuSettingsClick
      end
    end
    object mnuHelp: TMenuItem
      Caption = '&Help'
      object mnuManual: TMenuItem
        Caption = '&How to use'
        ShortCut = 112
        OnClick = mnuManualClick
      end
      object mnuAbout: TMenuItem
        Caption = '&About'
        OnClick = mnuAboutClick
      end
    end
  end
  object tmrAutoSave: TTimer
    Enabled = False
    OnTimer = tmrAutoSaveTimer
    Left = 576
    Top = 8
  end
  object dlgExport: TSaveDialog
    DefaultExt = 'sql'
    Filter = 'SQL script|*.sql'
    Left = 616
    Top = 8
  end
end
