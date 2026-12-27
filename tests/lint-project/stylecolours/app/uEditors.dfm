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
  object OkEditor: TcxTextEdit
    Left = 8
    Top = 38
    Width = 120
    Height = 21
    Style.Color = clYellow
    Style.TextColor = clBlack
  end
end
