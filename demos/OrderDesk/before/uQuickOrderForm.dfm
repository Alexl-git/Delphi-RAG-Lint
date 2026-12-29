object frmQuickOrder: TfrmQuickOrder
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Quick order'
  ClientHeight = 128
  ClientWidth = 320
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poOwnerFormCenter
  TextHeight = 15
  object lblArticle: TLabel
    Left = 16
    Top = 20
    Width = 34
    Height = 15
    Caption = 'Article'
  end
  object lblPieces: TLabel
    Left = 16
    Top = 52
    Width = 34
    Height = 15
    Caption = 'Pieces'
  end
  object edtArticle: TEdit
    Left = 96
    Top = 16
    Width = 208
    Height = 23
    TabOrder = 0
  end
  object edtPieces: TEdit
    Left = 96
    Top = 48
    Width = 64
    Height = 23
    TabOrder = 1
  end
  object btnOK: TButton
    Left = 144
    Top = 88
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 2
  end
  object btnCancel: TButton
    Left = 229
    Top = 88
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 3
  end
end
