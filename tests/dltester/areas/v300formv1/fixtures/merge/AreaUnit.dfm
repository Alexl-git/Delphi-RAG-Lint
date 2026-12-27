object AreaForm: TAreaForm
  Left = 0
  Top = 0
  ClientHeight = 300
  ClientWidth = 400
  PixelsPerInch = 96
  object Boxed: TPanel
    Left = 0
    Top = 0
    Width = 100
    Height = 50
    DesignSize = (
      91
      41)
    TabOrder = 0
  end
  object Bevelled: TPanel
    Left = 200
    Top = 0
    Width = 100
    Height = 50
    BevelKind = bkTile
    DesignSize = (
      96
      46)
    TabOrder = 6
  end
  object Broken: TPanel
    Left = 100
    Top = 0
    Width = 100
    Height = 50
    BevelKind = bkTile
    DesignSize = (
      100)
    TabOrder = 1
  end
  object Tabs: TPageControl
    Left = 0
    Top = 60
    Width = 200
    Height = 120
    ActivePage = OwnSheet
    TabOrder = 2
    object OwnSheet: TTabSheet
      DesignSize = (
        192
        89)
    end
    object OtherSheet: TTabSheet
    end
  end
  object FlatTabs: TPageControl
    Left = 200
    Top = 60
    Width = 200
    Height = 120
    ActivePage = FlatSheet
    Style = tsFlatButtons
    TabOrder = 3
    object FlatSheet: TTabSheet
      DesignSize = (
        192
        110)
    end
  end
  object LowTabs: TPageControl
    Left = 0
    Top = 180
    Width = 200
    Height = 120
    ActivePage = LowSheet
    TabOrder = 4
    TabPosition = tpBottom
    object LowSheet: TTabSheet
      DesignSize = (
        192
        89)
    end
  end
  object SideTabs: TPageControl
    Left = 200
    Top = 180
    Width = 200
    Height = 120
    ActivePage = SideSheet
    TabOrder = 5
    TabPosition = tpLeft
    object SideSheet: TTabSheet
      DesignSize = (
        170
        112)
    end
  end
end
