object EditorForm: TEditorForm
  ClientHeight = 500
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitEditor: TcxTextEdit
    Left = 8
    Top = 8
    Width = 120
    Height = 21
    Style.Color = clYellow
    Style.Font.Color = clBlack
  end
  object OkGroup: TcxGroupBox
    Left = 8
    Top = 150
    Width = 120
    Height = 60
    Caption = 'Customer'
    Style.Color = clYellow
  end
  object OkReport: TfrxMemoView
    Left = 200
    Top = 8
    Width = 120
    Height = 21
    Color = clWhite
    Font.Color = clBlack
  end
  object HitPlain: TEdit
    Left = 8
    Top = 100
    Width = 120
    Height = 21
    Color = clWhite
  end
  object OkEditor: TcxTextEdit
    Left = 8
    Top = 38
    Width = 120
    Height = 21
    Style.Color = clYellow
    Style.TextColor = clBlack
  end
end
