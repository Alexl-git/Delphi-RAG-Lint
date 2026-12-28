object Commands: TCommands
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  object OpenDialog: TOpenDialog
  end
  object Actions: TActionList
    object HitFilter: TAction
      Caption = 'Filter'
      ShortCut = 32838
    end
    object OkLeave: TAction
      Caption = 'E&xit'
      ShortCut = 32856
    end
    object OkNext: TAction
      Caption = 'Next'
      ShortCut = 32846
    end
    object HitCloseAll: TAction
      Caption = 'Close all'
      ShortCut = 16463
    end
    object OkPaint: TAction
      Caption = 'Paint'
      ShortCut = 16464
    end
    object OkPick: TAction
      Caption = 'Pick'
      ShortCut = 16464
    end
    object OkCopy: TAction
      Caption = 'Copy'
      ShortCut = 16451
    end
  end
  object Menu: TMainMenu
    object FileMenu: TMenuItem
      Caption = '&File'
      object HitFont: TMenuItem
        Caption = 'Font..'
      end
      object OkFont: TMenuItem
        Caption = 'Font...'
      end
      object HitOpen: TMenuItem
        Caption = 'Open'
        OnClick = OpenClick
      end
      object OkOpen: TMenuItem
        Caption = 'Open...'
        OnClick = OpenClick
      end
      object OkSave: TMenuItem
        Caption = 'Save'
        OnClick = SaveClick
      end
      object OkAbout: TMenuItem
        Caption = 'About'
        OnClick = AboutClick
      end
    end
    object ExitMenu: TMenuItem
      Caption = 'E&xit'
    end
  end
  object HitWordy: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Hint = 'word word word word word word word word word word word word word word word word word word word word word word word word word word'
    Caption = 'First'
  end
  object OkWordy: TButton
    Left = 8
    Top = 48
    Width = 75
    Height = 25
    Hint = 'word word word word word word word word word word word word word word word word word word word word word word word word word'
    Caption = 'Second'
  end
  object OkStatusBar: TButton
    Left = 8
    Top = 88
    Width = 75
    Height = 25
    Hint = 'Short|word word word word word word word word word word word word word word word word word word word word word word word word word word'
    Caption = 'Third'
  end
  object OkSwitchedOff: TButton
    Left = 8
    Top = 128
    Width = 75
    Height = 25
    Hint = 'word word word word word word word word word word word word word word word word word word word word word word word word word word'
    Caption = 'Fourth'
    ParentShowHint = False
    ShowHint = False
  end
end
