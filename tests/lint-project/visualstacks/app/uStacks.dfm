object Stacks: TStacks
  BorderStyle = bsDialog
  ClientHeight = 560
  ClientWidth = 560
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Table: TPanel
    Left = 0
    Top = 0
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Row1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object ERow1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Row2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object ERow2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object HitRow3: TPanel
      Left = 0
      Top = 80
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EHitRow3: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Row4: TPanel
      Left = 0
      Top = 120
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object ERow4: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object EmptyEnd: TPanel
    Left = 110
    Top = 0
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Blank1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EBlank1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Blank2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EBlank2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object OkBlank3: TPanel
      Left = 0
      Top = 80
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EBlank3: TEdit
        Left = 4
        Top = 0
        Width = 60
        Height = 19
      end
    end
  end
  object Columns: TPanel
    Left = 220
    Top = 0
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Col1: TPanel
      Left = 0
      Top = 0
      Width = 60
      Height = 100
      Align = alLeft
      BevelOuter = bvNone
    end
    object HitCol2: TEdit
      Left = 60
      Top = 0
      Width = 60
      Height = 100
      Align = alLeft
    end
  end
  object Bottoms: TPanel
    Left = 330
    Top = 0
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Low1: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 60
      Align = alBottom
      BevelOuter = bvNone
    end
    object HitLow2: TEdit
      Left = 0
      Top = -20
      Width = 100
      Height = 60
      Align = alBottom
    end
  end
  object Rights: TPanel
    Left = 440
    Top = 0
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Far1: TPanel
      Left = 40
      Top = 0
      Width = 60
      Height = 100
      Align = alRight
      BevelOuter = bvNone
    end
    object HitFar2: TEdit
      Left = -20
      Top = 0
      Width = 60
      Height = 100
      Align = alRight
    end
  end
  object Both: TPanel
    Left = 0
    Top = 110
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object HitBothTop: TEdit
      Left = 0
      Top = 0
      Width = 100
      Height = 70
      Align = alTop
    end
    object BothLow: TEdit
      Left = 0
      Top = 40
      Width = 100
      Height = 60
      Align = alBottom
    end
  end
  object Margins: TPanel
    Left = 110
    Top = 110
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Mar1: TEdit
      Left = 3
      Top = 3
      Width = 94
      Height = 44
      AlignWithMargins = True
      Align = alTop
    end
    object HitMar2: TEdit
      Left = 3
      Top = 53
      Width = 94
      Height = 50
      AlignWithMargins = True
      Align = alTop
    end
  end
  object Hidden: TPanel
    Left = 220
    Top = 110
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Hid1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EHid1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Hid2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      Visible = False
      object EHid2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object OkHid3: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EOkHid3: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object Scrolls: TScrollBox
    Left = 330
    Top = 110
    Width = 100
    Height = 100
    BorderStyle = bsNone
    object Scr1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EScr1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Scr2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EScr2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object OkScr3: TPanel
      Left = 0
      Top = 80
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EOkScr3: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object Auto: TPanel
    Left = 440
    Top = 110
    Width = 100
    Height = 100
    BevelOuter = bvNone
    AutoSize = True
    object Aut1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EAut1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Aut2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EAut2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object OkAut3: TPanel
      Left = 0
      Top = 80
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EOkAut3: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object CodeSize: TPanel
    Left = 0
    Top = 220
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Cod1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object ECod1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Cod2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object ECod2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object OkCod3: TPanel
      Left = 0
      Top = 80
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EOkCod3: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object CodeShow: TPanel
    Left = 110
    Top = 220
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Sho1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object ESho1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Sho2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object ESho2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object OkSho3: TPanel
      Left = 0
      Top = 80
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EOkSho3: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object Exact: TPanel
    Left = 220
    Top = 220
    Width = 100
    Height = 80
    BevelOuter = bvNone
    object Exa1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EExa1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object OkExa2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EOkExa2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object Framed: TPanel
    Left = 330
    Top = 220
    Width = 100
    Height = 100
    BevelOuter = bvNone
    BevelKind = bkFlat
    object Fra1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EFra1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Fra2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EFra2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object HitFra3: TPanel
      Left = 0
      Top = 80
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EHitFra3: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object FramedNear: TPanel
    Left = 440
    Top = 220
    Width = 100
    Height = 100
    BevelOuter = bvNone
    BevelKind = bkFlat
    object Nea1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 50
      Align = alTop
      BevelOuter = bvNone
      object ENea1: TEdit
        Left = 4
        Top = 26
        Width = 60
        Height = 21
      end
    end
    object OkNea2: TPanel
      Left = 0
      Top = 50
      Width = 100
      Height = 49
      Align = alTop
      BevelOuter = bvNone
      object EOkNea2: TEdit
        Left = 4
        Top = 25
        Width = 60
        Height = 21
      end
    end
  end
  object Lines: TPanel
    Left = 0
    Top = 330
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Lin1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object ELin1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Lin2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 60
      Align = alTop
      BevelOuter = bvNone
      object ELin2: TEdit
        Left = 4
        Top = 36
        Width = 60
        Height = 21
      end
    end
    object OkLine: TBevel
      Left = 0
      Top = 100
      Width = 100
      Height = 6
      Align = alTop
    end
  end
  object Away: TPanel
    Left = 110
    Top = 330
    Width = 100
    Height = 100
    BevelOuter = bvNone
    Visible = False
    object Awa1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EAwa1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Awa2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EAwa2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object OkAwa3: TPanel
      Left = 0
      Top = 80
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EOkAwa3: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object Mystery: TMystery
    Left = 220
    Top = 330
    Width = 100
    Height = 100
    object Mys1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EMys1: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object Mys2: TPanel
      Left = 0
      Top = 40
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EMys2: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
    object OkMys3: TPanel
      Left = 0
      Top = 80
      Width = 100
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      object EOkMys3: TEdit
        Left = 4
        Top = 16
        Width = 60
        Height = 21
      end
    end
  end
  object Gap: TPanel
    Left = 440
    Top = 330
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Gap1: TEdit
      Left = 0
      Top = 0
      Width = 100
      Height = 40
      Align = alTop
    end
    object GapText: TLabel
      Left = 0
      Top = 40
      Width = 100
      Align = alTop
    end
    object HitGap: TEdit
      Left = 0
      Top = 65
      Width = 100
      Height = 40
      Align = alTop
    end
  end
  object Below: TPanel
    Left = 0
    Top = 440
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Bel1: TEdit
      Left = 0
      Top = 0
      Width = 100
      Height = 60
      Align = alTop
    end
    object Bel2: TEdit
      Left = 0
      Top = 60
      Width = 100
      Height = 40
      Align = alTop
    end
    object HitBelow: TEdit
      Left = 0
      Top = 100
      Width = 100
      Height = 40
      Align = alTop
    end
    object Bel4: TEdit
      Left = 0
      Top = 140
      Width = 100
      Height = 40
      Align = alTop
    end
  end
  object Wrong: TPanel
    Left = 330
    Top = 330
    Width = 100
    Height = 100
    BevelOuter = bvNone
    object Wro1: TPanel
      Left = 0
      Top = 0
      Width = 100
      Height = 60
      Align = alTop
      BevelOuter = bvNone
      object EWro1: TEdit
        Left = 4
        Top = 36
        Width = 60
        Height = 21
      end
    end
    object OkWhole: TEdit
      Left = 0
      Top = 60
      Width = 100
      Height = 30
      Align = alTop
    end
    object HitStale: TEdit
      Left = 0
      Top = 70
      Width = 100
      Height = 30
      Align = alTop
    end
  end
end
