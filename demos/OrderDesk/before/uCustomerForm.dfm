object frmCustomer: TfrmCustomer
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Customer'
  ClientHeight = 224
  ClientWidth = 384
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poOwnerFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 15
  object lblName: TLabel
    Left = 16
    Top = 20
    Width = 32
    Height = 15
    Caption = 'Name'
  end
  object lblCity: TLabel
    Left = 16
    Top = 52
    Width = 21
    Height = 15
    Caption = 'City'
  end
  object lblEmail: TLabel
    Left = 16
    Top = 84
    Width = 34
    Height = 15
    Caption = 'E-mail'
  end
  object lblGrade: TLabel
    Left = 16
    Top = 116
    Width = 58
    Height = 15
    Caption = 'Price class'
  end
  object lblCredit: TLabel
    Left = 16
    Top = 148
    Width = 64
    Height = 15
    AutoSize = False
    Caption = 'Credit limit (EUR)'
  end
  object edtName: TEdit
    Left = 136
    Top = 16
    Width = 232
    Height = 23
    TabOrder = 0
  end
  object edtCity: TEdit
    Left = 136
    Top = 48
    Width = 232
    Height = 23
    TabOrder = 1
  end
  object edtEmail: TEdit
    Left = 136
    Top = 80
    Width = 232
    Height = 23
    TabOrder = 2
  end
  object cboGrade: TComboBox
    Left = 136
    Top = 112
    Width = 136
    Height = 23
    Style = csDropDownList
    TabOrder = 3
    Items.Strings = (
      'Standard'
      'Silver'
      'Gold')
  end
  object edtCredit: TEdit
    Left = 136
    Top = 144
    Width = 136
    Height = 23
    TabOrder = 4
  end
  object btnOK: TButton
    Left = 208
    Top = 184
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 5
  end
  object btnCancel: TButton
    Left = 293
    Top = 184
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 6
  end
end
