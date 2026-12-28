object Tabs: TTabs
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HitPages: TPageControl
    Left = 8
    Top = 8
    Width = 200
    Height = 100
    object Sheet1: TTabSheet
      Caption = 'General'
    end
  end
  object OkTwo: TPageControl
    Left = 8
    Top = 120
    Width = 200
    Height = 100
    object Sheet2: TTabSheet
      Caption = 'General'
    end
    object Sheet3: TTabSheet
      Caption = 'Colours'
    end
  end
  object OkGrows: TPageControl
    Left = 220
    Top = 8
    Width = 200
    Height = 100
    object Sheet4: TTabSheet
      Caption = 'General'
    end
  end
end
