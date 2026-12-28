object Menus: TMenus
  ClientHeight = 300
  ClientWidth = 500
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Actions: TActionList
    object HitAltGr: TAction
      Caption = 'Euro'
      ShortCut = 49221
    end
    object OkShift: TAction
      Caption = 'Find'
      ShortCut = 24646
    end
  end
  object Menu: TMainMenu
    object HitMore: TMenuItem
      Caption = 'More...'
      object OkOpen: TMenuItem
        Caption = 'Open...'
      end
    end
  end
end
