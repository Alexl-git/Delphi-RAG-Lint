object TwiceForm: TTwiceForm
  Left = 100
  Top = 100
  BorderStyle = bsDialog
  Caption = 'Dialog'
  Position = poScreenCenter
  Menu = MainMenu
  ClientHeight = 300
  ClientWidth = 400
  PixelsPerInch = 96
  TextHeight = 13
  object OkFirst: TButton
    Left = 10
    Top = 10
    Width = 75
    Height = 25
    Caption = 'Delete'
    TabOrder = 0
    OnClick = SaveClick
  end
  object HitSecond: TButton
    Left = 90
    Top = 10
    Width = 75
    Height = 25
    Caption = '&Delete...'
    TabOrder = 1
    OnClick = OtherClick
  end
  object OkBelow: TButton
    Left = 10
    Top = 100
    Width = 75
    Height = 25
    Caption = 'Delete'
    TabOrder = 2
    OnClick = OtherClick
  end
  object OkDots: TButton
    Left = 10
    Top = 150
    Width = 75
    Height = 25
    Caption = '...'
    TabOrder = 3
    OnClick = OtherClick
  end
  object OkDotsToo: TButton
    Left = 90
    Top = 150
    Width = 75
    Height = 25
    Caption = '...'
    TabOrder = 4
    OnClick = SaveClick
  end
  object OkFar: TButton
    Left = 310
    Top = 10
    Width = 75
    Height = 25
    Caption = 'Delete'
    TabOrder = 5
    OnClick = FarClick
  end
  object MainMenu: TMainMenu
    Left = 300
    Top = 10
    object OkSave: TMenuItem
      Caption = '&Save'
      OnClick = SaveClick
    end
    object HitSave: TMenuItem
      Caption = 'S&ave'
      OnClick = OtherClick
    end
    object OkSameHandler: TMenuItem
      Caption = 'Save'
      OnClick = SaveClick
    end
  end
end
