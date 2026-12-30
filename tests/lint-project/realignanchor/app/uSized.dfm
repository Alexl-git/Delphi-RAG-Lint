object SizedForm: TSizedForm
  Left = 0
  Top = 0
  Caption = 'SizedForm'
  ClientHeight = 320
  ClientWidth = 900
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  Scaled = False
  object SideLarge: TPanel
    Left = 0
    Top = 0
    Width = 240
    Height = 300
    BevelOuter = bvNone
    object InSideLarge: TPanel
      Left = 0
      Top = 0
      Width = 240
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      object HitLarge: TcxLabel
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
      object EdSideLarge: TEdit
        Left = 200
        Top = 0
        Width = 40
        Height = 30
        Align = alRight
      end
    end
  end
  object SideSmall: TPanel
    Left = 250
    Top = 0
    Width = 240
    Height = 300
    BevelOuter = bvNone
    object InSideSmall: TPanel
      Left = 0
      Top = 0
      Width = 240
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      object HitSmall: TcxLabel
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
      object EdSideSmall: TEdit
        Left = 200
        Top = 0
        Width = 40
        Height = 30
        Align = alRight
      end
    end
  end
  object SideCount: TPanel
    Left = 500
    Top = 0
    Width = 240
    Height = 300
    BevelOuter = bvNone
    object InSideCount: TPanel
      Left = 0
      Top = 0
      Width = 240
      Height = 30
      BevelOuter = bvNone
      Align = alTop
      object HitCount: TcxLabel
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
      object EdSideCount: TEdit
        Left = 200
        Top = 0
        Width = 40
        Height = 30
        Align = alRight
      end
    end
  end
end
