object MixedForm: TMixedForm
  ClientHeight = 500
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitHighlight: TPanel
    Left = 8
    Top = 8
    Width = 120
    Height = 21
    Caption = 'Selected'
    Color = clHighlight
    ParentBackground = False
  end
  object OkHighlight: TPanel
    Left = 8
    Top = 38
    Width = 120
    Height = 21
    Caption = 'Selected'
    Color = clHighlight
    Font.Color = clHighlightText
    ParentBackground = False
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkWindow: TPanel
    Left = 8
    Top = 68
    Width = 120
    Height = 21
    Caption = 'Plain'
    Color = clBtnFace
    ParentBackground = False
  end
end
