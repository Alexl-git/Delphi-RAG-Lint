object TabForm: TTabForm
  Left = 0
  Top = 0
  Caption = 'Tab'
  ClientHeight = 500
  ClientWidth = 600
  object pnlColumn: TPanel
    Left = 8
    Top = 8
    Width = 500
    Height = 90
    TabOrder = 0
    object edFirst: TEdit
      Left = 8
      Top = 8
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object edThird: TEdit
      Left = 8
      Top = 62
      Width = 100
      Height = 21
      TabOrder = 1
    end
    object edSecond: TEdit
      Left = 8
      Top = 35
      Width = 100
      Height = 21
      TabOrder = 2
    end
  end
  object pnlRow: TPanel
    Left = 8
    Top = 108
    Width = 500
    Height = 90
    TabOrder = 1
    object edRight: TEdit
      Left = 200
      Top = 8
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object edLeft: TEdit
      Left = 8
      Top = 9
      Width = 100
      Height = 21
      TabOrder = 1
    end
  end
  object pnlTwoColumns: TPanel
    Left = 8
    Top = 208
    Width = 500
    Height = 90
    TabOrder = 2
    object edA1: TEdit
      Left = 8
      Top = 8
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object edA2: TEdit
      Left = 8
      Top = 35
      Width = 100
      Height = 21
      TabOrder = 1
    end
    object edB1: TEdit
      Left = 200
      Top = 8
      Width = 100
      Height = 21
      TabOrder = 2
    end
    object edB2: TEdit
      Left = 200
      Top = 35
      Width = 100
      Height = 21
      TabOrder = 3
    end
  end
  object pnlSilent: TPanel
    Left = 8
    Top = 308
    Width = 500
    Height = 90
    TabOrder = 3
    object stCaption: TStaticText
      Left = 8
      Top = 72
      Width = 60
      Height = 17
      TabOrder = 4
    end
    object stCaption2: TStaticText
      Left = 8
      Top = 40
      Width = 60
      Height = 17
      TabOrder = 5
    end
    object edLow: TEdit
      Left = 8
      Top = 60
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object edNoStop: TEdit
      Left = 8
      Top = 8
      Width = 100
      Height = 21
      TabOrder = 1
      TabStop = False
    end
    object edHiddenOne: TEdit
      Left = 8
      Top = 30
      Width = 100
      Height = 21
      TabOrder = 2
      Visible = False
    end
    object edDocked: TEdit
      Left = 8
      Top = 0
      Width = 100
      Height = 21
      TabOrder = 3
      Align = alTop
    end
    object pbLow: TProgressBar
      Left = 200
      Top = 60
      Width = 60
      Height = 17
      TabOrder = 6
    end
    object pbHigh: TProgressBar
      Left = 200
      Top = 8
      Width = 60
      Height = 17
      TabOrder = 7
    end
    object ctlUpDown60: TUpDown
      Left = 300
      Top = 60
      Width = 60
      Height = 17
      TabOrder = 8
    end
    object ctlUpDown8: TUpDown
      Left = 300
      Top = 8
      Width = 60
      Height = 17
      TabOrder = 9
    end
    object ctlToolBar60: TToolBar
      Left = 380
      Top = 60
      Width = 60
      Height = 17
      TabOrder = 10
    end
    object ctlToolBar8: TToolBar
      Left = 380
      Top = 8
      Width = 60
      Height = 17
      TabOrder = 11
    end
  end
  object pnlHeads: TPanel
    Left = 8
    Top = 408
    Width = 500
    Height = 90
    TabOrder = 4
    object edBody: TEdit
      Left = 8
      Top = 60
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object pnlCaptionOnly: TPanel
      Left = 8
      Top = 8
      Width = 100
      Height = 21
      TabOrder = 1
      object pnlDeep: TPanel
        Left = 2
        Top = 2
        Width = 60
        Height = 17
        TabOrder = 0
        object stDeep: TStaticText
          Left = 2
          Top = 2
          Width = 40
          Height = 13
          TabOrder = 0
        end
      end
    end
  end
  object pnlFilled: TPanel
    Left = 308
    Top = 408
    Width = 500
    Height = 90
    TabOrder = 5
    object edBelow: TEdit
      Left = 8
      Top = 60
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object pnlWithEdit: TPanel
      Left = 8
      Top = 8
      Width = 100
      Height = 21
      TabOrder = 1
      object edInside: TEdit
        Left = 2
        Top = 2
        Width = 60
        Height = 17
        TabOrder = 0
      end
    end
  end
end
