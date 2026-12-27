object Dialog: TDialog
  BorderStyle = bsDialog
  ClientHeight = 200
  ClientWidth = 300
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitOnDialog: TButton
    Left = 280
    Top = 8
    Width = 75
    Height = 25
  end
  object Client: TPanel
    Left = 0
    Top = 40
    Width = 300
    Height = 100
    Align = alClient
    object HitClientFixed: TButton
      Left = 280
      Top = 8
      Width = 75
      Height = 25
    end
  end
end
