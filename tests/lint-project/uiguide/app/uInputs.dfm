object Inputs: TInputs
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitAlone: TEdit
    Left = 300
    Top = 250
    Width = 100
    Height = 21
  end
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 40
    Height = 13
    Caption = 'Name'
  end
  object OkBeside: TEdit
    Left = 60
    Top = 8
    Width = 100
    Height = 21
  end
  object FromLabel: TLabel
    Left = 8
    Top = 40
    Width = 40
    Height = 13
    Caption = 'From'
  end
  object OkBelow: TEdit
    Left = 8
    Top = 56
    Width = 60
    Height = 21
  end
  object OkUntil: TEdit
    Left = 80
    Top = 56
    Width = 60
    Height = 21
  end
  object OkPrompt: TEdit
    Left = 300
    Top = 8
    Width = 100
    Height = 21
    TextHint = 'Search'
  end
  object OkFixed: TEdit
    Left = 300
    Top = 60
    Width = 100
    Height = 21
    ReadOnly = True
  end
  object Box: TGroupBox
    Left = 8
    Top = 100
    Width = 200
    Height = 60
    Caption = 'City'
    object OkInBox: TEdit
      Left = 60
      Top = 20
      Width = 100
      Height = 21
    end
  end
end
