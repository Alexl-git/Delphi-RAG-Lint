object InputsCx: TInputsCx
  ClientHeight = 420
  ClientWidth = 620
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object PathLabel: TcxLabel
    Left = 24
    Top = 216
    Caption = 'Drawings Location'
  end
  object OkUnder: TcxTextEdit
    Left = 24
    Top = 236
    Width = 453
  end
  object CountLabel: TcxLabel
    Left = 24
    Top = 60
    Caption = 'Quantity'
  end
  object OkBeside: TcxTextEdit
    Left = 120
    Top = 60
    Width = 80
  end
  object HitBare: TcxTextEdit
    Left = 480
    Top = 120
    Width = 80
  end
  object FarLabel: TcxLabel
    Left = 24
    Top = 330
    Caption = 'Far'
  end
  object HitFar: TcxTextEdit
    Left = 400
    Top = 330
    Width = 80
  end
  object HighLabel: TcxLabel
    Left = 24
    Top = 10
    Caption = 'High above'
  end
  object EmptyLabel: TcxLabel
    Left = 480
    Top = 160
  end
  object HitEmpty: TcxTextEdit
    Left = 480
    Top = 180
    Width = 80
  end
  object Box: TGroupBox
    Left = 24
    Top = 360
    Width = 300
    Height = 50
    object FixedLabel: TcxLabel
      Left = 8
      Top = 16
      AutoSize = False
      Caption = 'Size not stored'
    end
    object OkNotJudged: TcxTextEdit
      Left = 120
      Top = 16
      Width = 80
    end
  end
end
