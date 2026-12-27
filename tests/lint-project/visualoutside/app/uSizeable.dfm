object Sizeable: TSizeable
  ClientHeight = 400
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object TopPanel: TPanel
    Left = 0
    Top = 0
    Width = 600
    Height = 50
    Align = alTop
    object HitDown: TButton
      Left = 8
      Top = 30
      Width = 75
      Height = 25
    end
    object OkRight: TButton
      Left = 580
      Top = 8
      Width = 75
      Height = 25
    end
    object HitTiedRight: TButton
      Left = 580
      Top = 8
      Width = 75
      Height = 25
      Anchors = [akTop, akRight]
    end
    object HitLeft: TEdit
      Left = -20
      Top = 8
      Width = 75
      Height = 21
    end
    object OkInside: TButton
      Left = 100
      Top = 8
      Width = 75
      Height = 25
    end
    object OkOnePixel: TButton
      Left = 200
      Top = 26
      Width = 75
      Height = 25
    end
    object HitWhollyBelow: TEdit
      Left = 300
      Top = 80
      Width = 75
      Height = 21
    end
    object OkBevel: TBevel
      Left = 380
      Top = 40
      Width = 75
      Height = 25
    end
    object OkHidden: TButton
      Left = 8
      Top = 30
      Width = 75
      Height = 25
      Visible = False
    end
    object OkMoved: TButton
      Left = 8
      Top = 30
      Width = 75
      Height = 25
    end
    object OkOtherUnit: TButton
      Left = 8
      Top = 30
      Width = 75
      Height = 25
    end
  end
  object ClientPanel: TPanel
    Left = 0
    Top = 50
    Width = 600
    Height = 200
    Align = alClient
    object OkGrows: TButton
      Left = 580
      Top = 8
      Width = 75
      Height = 25
    end
    object OkGrowsDown: TButton
      Left = 8
      Top = 190
      Width = 75
      Height = 25
    end
    object OkWhollyGrows: TButton
      Left = 700
      Top = 8
      Width = 75
      Height = 25
    end
  end
  object ScrollArea: TScrollBox
    Left = 0
    Top = 250
    Width = 200
    Height = 50
    object OkScrolls: TButton
      Left = 180
      Top = 40
      Width = 75
      Height = 25
    end
  end
  object SelfSized: TPanel
    Left = 200
    Top = 250
    Width = 100
    Height = 50
    AutoSize = True
    object OkSelfSized: TButton
      Left = 80
      Top = 8
      Width = 75
      Height = 25
    end
  end
  object Resized: TPanel
    Left = 300
    Top = 250
    Width = 100
    Height = 50
    object OkParentResized: TButton
      Left = 80
      Top = 8
      Width = 75
      Height = 25
    end
  end
  object Fixed: TPanel
    Left = 400
    Top = 250
    Width = 100
    Height = 50
    object HitCorner: TButton
      Left = 80
      Top = 40
      Width = 75
      Height = 25
    end
    object HitWhollyRight: TButton
      Left = 150
      Top = 8
      Width = 75
      Height = 25
    end
    object Inner: TPanel
      Left = 10
      Top = 10
      Width = 200
      Height = 20
      Align = alTop
      object OkInInner: TButton
        Left = 8
        Top = 0
        Width = 75
        Height = 20
      end
    end
  end
  object Tied: TPanel
    Left = 400
    Top = 310
    Width = 100
    Height = 50
    DesignSize = (
    90
    50)
    object OkOtherDesignSize: TButton
      Left = 80
      Top = 8
      Width = 75
      Height = 25
      Anchors = [akTop, akRight]
    end
  end
  object Box: TGroupBox
    Left = 0
    Top = 310
    Width = 200
    Height = 60
    object OkBlankEnd: TLabel
      Left = 150
      Top = 10
      Width = 90
      Height = 13
      AutoSize = False
      Caption = 'Name'
    end
    object HitText: TLabel
      Left = 150
      Top = 24
      Width = 120
      Height = 13
      AutoSize = False
      Caption = 'Customer number'
    end
    object OkUnknownText: TLabel
      Left = 150
      Top = 38
      Width = 90
      Height = 13
      Caption = 'OkUnknownText'
    end
    object OkCheckEnd: TCheckBox
      Left = 130
      Top = 40
      Width = 100
      Height = 17
      Caption = 'Paid'
    end
    object HitCheck: TCheckBox
      Left = 150
      Top = 40
      Width = 100
      Height = 17
      Caption = 'Paid in advance'
    end
  end
  object OkOnForm: TButton
    Left = 580
    Top = 370
    Width = 75
    Height = 25
  end
end
