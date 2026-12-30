object ScaledForm: TScaledForm
  Left = 0
  Top = 0
  Caption = 'ScaledForm'
  ClientHeight = 320
  ClientWidth = 900
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object SideLargeS: TPanel
    Left = 0
    Top = 0
    Width = 240
    Height = 300
    BevelOuter = bvNone
    object InSideLargeS: TPanel
      Left = 0
      Top = 0
      Width = 240
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      object HitLargeS: TcxLabel
        Left = 0
        Top = 0
        Width = 60
        Height = 30
        AutoSize = False
        Caption = 'Customer number of the last order'
        Properties.Alignment.Horz = taRightJustify
        Align = alLeft
        AnchorX = 60
      end
      object EdSideLargeS: TEdit
        Left = 200
        Top = 0
        Width = 40
        Height = 30
        Align = alRight
      end
    end
  end
  object SideSmallS: TPanel
    Left = 250
    Top = 0
    Width = 240
    Height = 300
    BevelOuter = bvNone
    object InSideSmallS: TPanel
      Left = 0
      Top = 0
      Width = 240
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      object HitSmallS: TcxLabel
        Left = 0
        Top = 0
        Width = 60
        Height = 30
        AutoSize = False
        Caption = 'Customer number of the last order'
        Properties.Alignment.Horz = taRightJustify
        Align = alLeft
        AnchorX = 60
      end
      object EdSideSmallS: TEdit
        Left = 200
        Top = 0
        Width = 40
        Height = 30
        Align = alRight
      end
    end
  end
  object SideCountS: TPanel
    Left = 500
    Top = 0
    Width = 240
    Height = 300
    BevelOuter = bvNone
    object InSideCountS: TPanel
      Left = 0
      Top = 0
      Width = 240
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      object HitCountS: TcxLabel
        Left = 0
        Top = 0
        Width = 60
        Height = 30
        AutoSize = False
        Caption = 'Customer number of the last order'
        Properties.Alignment.Horz = taRightJustify
        Align = alLeft
        AnchorX = 60
      end
      object EdSideCountS: TEdit
        Left = 200
        Top = 0
        Width = 40
        Height = 30
        Align = alRight
      end
    end
  end
end
