object PairForm: TPairForm
  ClientHeight = 500
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitBack: TEdit
    Left = 8
    Top = 8
    Width = 120
    Height = 21
    Color = clYellow
  end
  object HitText: TEdit
    Left = 8
    Top = 38
    Width = 120
    Height = 21
    Font.Color = clNavy
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object HitSurface: TPanel
    Left = 8
    Top = 98
    Width = 120
    Height = 21
    Color = clCream
    ParentBackground = False
    object InsideLabel: TLabel
      Left = 8
      Top = 68
      Width = 120
      Height = 21
      Caption = 'Customer'
    end
  end
  object OkBoth: TEdit
    Left = 8
    Top = 128
    Width = 120
    Height = 21
    Color = clYellow
    Font.Color = clBlack
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkMiddle: TEdit
    Left = 8
    Top = 158
    Width = 120
    Height = 21
    Color = clTeal
  end
  object OkCode: TEdit
    Left = 8
    Top = 188
    Width = 120
    Height = 21
    Color = clYellow
  end
  object OkRed: TEdit
    Left = 8
    Top = 218
    Width = 120
    Height = 21
    Font.Color = clRed
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkSystem: TEdit
    Left = 8
    Top = 248
    Width = 120
    Height = 21
    Color = clBtnFace
  end
end
