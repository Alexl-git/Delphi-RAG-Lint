object frmSettings: TfrmSettings
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Settings'
  ClientHeight = 160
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
  object lblCompany: TLabel
    Left = 16
    Top = 20
    Width = 87
    Height = 15
    Caption = 'Company name'
  end
  object lblVat: TLabel
    Left = 16
    Top = 52
    Width = 60
    Height = 15
    Caption = 'Tax rate (%)'
  end
  object lblAutoSave: TLabel
    Left = 16
    Top = 84
    Width = 112
    Height = 15
    Caption = 'Save every (minutes)'
  end
  object edtCompany: TEdit
    Left = 160
    Top = 16
    Width = 208
    Height = 23
    TabOrder = 0
  end
  object edtVat: TEdit
    Left = 160
    Top = 48
    Width = 72
    Height = 23
    TabOrder = 1
  end
  object edtAutoSave: TEdit
    Left = 160
    Top = 80
    Width = 72
    Height = 23
    TabOrder = 2
  end
  object btnOK: TButton
    Left = 208
    Top = 120
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 3
  end
  object btnCancel: TButton
    Left = 293
    Top = 120
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 4
  end
end
