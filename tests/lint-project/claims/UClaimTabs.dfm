object ClaimTabs: TClaimTabs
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
end
