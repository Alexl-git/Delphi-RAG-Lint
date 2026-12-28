object ResultForm: TResultForm
  Left = 100
  Top = 100
  BorderStyle = bsDialog
  Caption = 'Dialog'
  Position = poScreenCenter
  OnCreate = FormCreate
  ClientHeight = 300
  ClientWidth = 400
  PixelsPerInch = 96
  TextHeight = 13
  object HitCancel: TButton
    Left = 10
    Top = 10
    Width = 75
    Height = 25
    Caption = '&Cancel'
    ModalResult = 1
    TabOrder = 0
  end
  object HitKind: TBitBtn
    Left = 90
    Top = 10
    Width = 75
    Height = 25
    Caption = 'OK'
    Kind = bkCancel
    TabOrder = 1
  end
  object OkCancel: TButton
    Left = 10
    Top = 50
    Width = 75
    Height = 25
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
  object OkClose: TButton
    Left = 90
    Top = 50
    Width = 75
    Height = 25
    Caption = 'Close'
    ModalResult = 1
    TabOrder = 3
  end
  object OkNo: TButton
    Left = 170
    Top = 50
    Width = 75
    Height = 25
    Caption = 'No'
    ModalResult = 2
    TabOrder = 4
  end
  object OkCoded: TButton
    Left = 250
    Top = 50
    Width = 75
    Height = 25
    Caption = 'OK'
    ModalResult = 2
    TabOrder = 5
  end
end
