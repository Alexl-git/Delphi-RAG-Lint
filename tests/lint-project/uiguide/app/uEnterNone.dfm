object EnterNone: TEnterNone
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  BorderStyle = bsDialog
  object HitOk: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'OK'
    ModalResult = 1
  end
  object OkCancel: TButton
    Left = 90
    Top = 8
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
  object OkName: TEdit
    Left = 8
    Top = 60
    Width = 100
    Height = 21
    TextHint = 'Name'
  end
end
