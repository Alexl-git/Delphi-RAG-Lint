object PlainForm: TPlainForm
  Color = clWhite
  Font.Color = clBlack
  ClientHeight = 600
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object FixLabel: TLabel
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Caption = 'Name'
    Font.Color = clBlack
    ParentFont = False
  end
  object FixEdit: TEdit
    Left = 8
    Top = 38
    Width = 121
    Height = 21
    Color = clWhite
    Font.Color = clBlack
    ParentFont = False
  end
  object FixNumber: TEdit
    Left = 8
    Top = 68
    Width = 121
    Height = 21
    Color = 16777215
  end
  object FixFace: TPanel
    Left = 8
    Top = 98
    Width = 121
    Height = 21
    Caption = 'Totals'
    Color = 15790320
    ParentBackground = False
  end
end
