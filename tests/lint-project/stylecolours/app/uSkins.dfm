object SkinForm: TSkinForm
  ClientHeight = 500
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Skin: TdxSkinController
    NativeStyle = False
    SkinName = 'WXI'
  end
  object HitSkin: TcxButton
    Left = 8
    Top = 8
    Width = 120
    Height = 21
    LookAndFeel.SkinName = 'Office2019Black'
  end
  object OkSkin: TcxButton
    Left = 8
    Top = 38
    Width = 120
    Height = 21
    LookAndFeel.SkinName = 'WXI'
  end
end
