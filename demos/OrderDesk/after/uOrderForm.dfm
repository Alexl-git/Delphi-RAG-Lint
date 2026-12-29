object frmOrder: TfrmOrder
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Order'
  ClientHeight = 384
  ClientWidth = 512
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poOwnerFormCenter
  TextHeight = 15
  object lblCustomer: TLabel
    Left = 16
    Top = 12
    Width = 480
    Height = 15
    AutoSize = False
    Caption = 'Customer'
  end
  object lblDate: TLabel
    Left = 16
    Top = 44
    Width = 24
    Height = 15
    Caption = 'Date'
  end
  object lblProduct: TLabel
    Left = 16
    Top = 264
    Width = 34
    Height = 15
    Caption = 'Article'
  end
  object lblQuantity: TLabel
    Left = 232
    Top = 264
    Width = 46
    Height = 15
    Caption = 'Quantity'
  end
  object lblPrice: TLabel
    Left = 304
    Top = 264
    Width = 26
    Height = 15
    Caption = 'Price'
  end
  object lblTotal: TLabel
    Left = 16
    Top = 320
    Width = 264
    Height = 15
    AutoSize = False
    Caption = 'Total after discount:'
  end
  object dtpDate: TDateTimePicker
    Left = 56
    Top = 40
    Width = 112
    Height = 23
    Date = 46000.000000000000000000
    Time = 0.500000000000000000
    TabOrder = 0
  end
  object chkPaid: TCheckBox
    Left = 192
    Top = 43
    Width = 97
    Height = 17
    Caption = 'Paid'
    TabOrder = 1
  end
  object lvItems: TListView
    Left = 16
    Top = 72
    Width = 480
    Height = 180
    Columns = <
      item
        Caption = 'Article'
        Width = 220
      end
      item
        Alignment = taRightJustify
        Caption = 'Quantity'
        Width = 70
      end
      item
        Alignment = taRightJustify
        Caption = 'Price'
        Width = 80
      end
      item
        Alignment = taRightJustify
        Caption = 'Amount'
        Width = 90
      end>
    ReadOnly = True
    RowSelect = True
    TabOrder = 2
    ViewStyle = vsReport
  end
  object edtProduct: TEdit
    Left = 16
    Top = 282
    Width = 208
    Height = 23
    TabOrder = 3
  end
  object edtQuantity: TEdit
    Left = 232
    Top = 282
    Width = 64
    Height = 23
    TabOrder = 4
  end
  object edtPrice: TEdit
    Left = 304
    Top = 282
    Width = 72
    Height = 23
    TabOrder = 5
  end
  object btnAddItem: TButton
    Left = 384
    Top = 281
    Width = 112
    Height = 25
    Caption = 'Add item'
    TabOrder = 6
    OnClick = btnAddItemClick
  end
  object btnRemoveItem: TButton
    Left = 384
    Top = 314
    Width = 112
    Height = 25
    Caption = 'Remove item'
    TabOrder = 7
    OnClick = btnRemoveItemClick
  end
  object btnOK: TButton
    Left = 336
    Top = 348
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 8
  end
  object btnCancel: TButton
    Left = 421
    Top = 348
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 9
  end
end
