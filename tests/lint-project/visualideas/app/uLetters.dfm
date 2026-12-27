object LetterForm: TLetterForm
  ClientHeight = 400
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  OnShow = FormShow
  object HitPanelA: TPanel
    Left = 0
    Top = 0
    Width = 200
    Height = 40
    object HitSaveFirst: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&Save'
    end
  end
  object HitPanelB: TPanel
    Left = 0
    Top = 50
    Width = 200
    Height = 40
    object HitSaveSecond: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&Send'
    end
  end
  object OkSiblingA: TButton
    Left = 300
    Top = 0
    Width = 75
    Height = 25
    Caption = '&Quit'
  end
  object OkSiblingB: TButton
    Left = 300
    Top = 30
    Width = 75
    Height = 25
    Caption = '&Query'
  end
  object OkBox: TGroupBox
    Left = 0
    Top = 100
    Width = 200
    Height = 60
    object OkNoFocus: TLabel
      Left = 8
      Top = 8
      Width = 40
      Height = 13
      Caption = 'S&ave'
    end
    object OkAmpersand: TButton
      Left = 8
      Top = 24
      Width = 75
      Height = 25
      Caption = 'Black && white'
    end
    object OkCodeCaption: TButton
      Left = 90
      Top = 24
      Width = 75
      Height = 25
      Caption = '&Send'
    end
  end
  object OkApply: TButton
    Left = 300
    Top = 60
    Width = 75
    Height = 25
    Caption = '&Apply'
  end
  object OkTurnA: TPanel
    Left = 0
    Top = 170
    Width = 100
    Height = 40
    object OkTurnNext: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&Next'
    end
  end
  object OkTurnB: TPanel
    Left = 110
    Top = 170
    Width = 100
    Height = 40
    object OkTurnNo: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&No'
    end
  end
  object OkStackA: TPanel
    Left = 0
    Top = 220
    Width = 100
    Height = 40
    object OkStackMore: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&More'
    end
  end
  object OkStackB: TPanel
    Left = 0
    Top = 220
    Width = 100
    Height = 40
    object OkStackMove: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&Move'
    end
  end
  object HitEdit: TEdit
    Left = 320
    Top = 200
    Width = 100
    Height = 21
  end
  object HitLabelBox: TGroupBox
    Left = 300
    Top = 230
    Width = 200
    Height = 40
    object HitLabel: TLabel
      Left = 8
      Top = 8
      Width = 40
      Height = 13
      Caption = '&Zip'
      FocusControl = HitEdit
    end
  end
  object HitZoomBox: TGroupBox
    Left = 300
    Top = 280
    Width = 200
    Height = 40
    object HitZoom: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&Zoom'
    end
  end
  object OkHiddenBox: TPanel
    Left = 0
    Top = 270
    Width = 100
    Height = 40
    Visible = False
    object OkHidden: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&Zero'
    end
  end
  object OkPages: TPageControl
    Left = 0
    Top = 310
    Width = 190
    Height = 90
    object OkSheetA: TTabSheet
      Left = 4
      Top = 24
      Width = 180
      Height = 70
      Caption = 'First'
      object OkOpen: TButton
        Left = 8
        Top = 8
        Width = 75
        Height = 25
        Caption = '&Open'
      end
    end
    object OkSheetB: TTabSheet
      Left = 4
      Top = 24
      Width = 180
      Height = 70
      Caption = 'Second'
      object OkOther: TButton
        Left = 8
        Top = 8
        Width = 75
        Height = 25
        Caption = '&Other'
      end
    end
  end
  object OkNotebook: TOldNotebook
    Left = 400
    Top = 0
    Width = 180
    Height = 90
    object TOldPage
      Left = 0
      Top = 0
      object OkPageBack: TButton
        Left = 8
        Top = 8
        Width = 75
        Height = 25
        Caption = '&Back'
      end
    end
    object TOldPage
      Left = 0
      Top = 0
      object OkPageBrowse: TButton
        Left = 8
        Top = 8
        Width = 75
        Height = 25
        Caption = '&Browse'
      end
    end
  end
end
