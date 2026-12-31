object Open: TOpen
  ClientHeight = 160
  ClientWidth = 776
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitWide: TEdit
    Left = 4
    Top = 32
    Width = 785
    Height = 21
  end
  object HitFar: TEdit
    Left = 900
    Top = 8
    Width = 60
    Height = 21
  end
  object OkOnePixel: TEdit
    Left = 4
    Top = 4
    Width = 773
    Height = 21
  end
  object OkTied: TEdit
    Left = 700
    Top = 4
    Width = 60
    Height = 21
    Anchors = [akTop, akRight]
  end
  object Side: TPanel
    Left = 0
    Top = 60
    Width = 200
    Height = 100
    Align = alLeft
    BevelOuter = bvNone
    object Ope1: TPanel
      Left = 0
      Top = 0
      Width = 200
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EOpe1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Ope2: TPanel
      Left = 0
      Top = 40
      Width = 200
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EOpe2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object HitOpen3: TPanel
      Left = 0
      Top = 80
      Width = 200
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EHitOpen3: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object Fixed: TPanel
    Left = 300
    Top = 60
    Width = 100
    Height = 30
    BevelOuter = bvNone
    object AlwaysCut: TEdit
      Left = 4
      Top = 20
      Width = 60
      Height = 21
    end
  end
  object OkMovedHere: TEdit
    Left = 700
    Top = 100
    Width = 200
    Height = 21
  end
end
