object HostForm: THostForm
  BorderStyle = bsDialog
  ClientHeight = 300
  ClientWidth = 400
  Font.Height = -11
  Font.Name = 'Tahoma'
  inline HitPart: TWidePart
    Left = 0
    Top = 0
    Width = 220
    Height = 100
    TabOrder = 0
  end
  inline OkPart: TWidePart
    Left = 0
    Top = 100
    Width = 300
    Height = 100
    TabOrder = 1
  end
  inline OkCodePart: TWidePart
    Left = 0
    Top = 200
    Width = 220
    Height = 100
    TabOrder = 2
  end
  object Tree: TFDGUIxFormsPanelTree
    Left = 300
    Top = 0
    Width = 100
    Height = 100
    TabOrder = 3
    inline OkTreePart: TWidePart
      Left = 0
      Top = 0
      Width = 90
      Height = 90
      TabOrder = 0
    end
  end
end
