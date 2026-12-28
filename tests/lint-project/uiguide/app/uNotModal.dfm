object NotModal: TNotModal
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  object OkOk: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'OK'
  end
  object OkCancel: TButton
    Left = 90
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Cancel'
  end
  object OkName: TEdit
    Left = 8
    Top = 60
    Width = 100
    Height = 21
    TextHint = 'Name'
  end
end
