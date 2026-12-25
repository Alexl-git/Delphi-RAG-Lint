object ClaimForm: TClaimForm
  Left = 0
  Top = 0
  Caption = 'Claims'
  ClientHeight = 500
  ClientWidth = 700
  Menu = MainMenu1
  object LabelName: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    Caption = '&Name'
  end
  object LabelTown: TLabel
    Left = 8
    Top = 32
    Width = 60
    Height = 13
    Caption = '&Town'
  end
  object LabelStreet: TLabel
    Left = 8
    Top = 56
    Width = 60
    Height = 13
    Caption = 'St&reet:'
  end
  object LabelFree: TLabel
    Left = 8
    Top = 80
    Width = 60
    Height = 13
    Caption = 'Nothing'
  end
  object LabelLinked: TLabel
    Left = 8
    Top = 104
    Width = 60
    Height = 13
    Caption = '&Zip'
    FocusControl = EditName
  end
  object EditName: TEdit
    Left = 80
    Top = 8
    Width = 120
    Height = 21
    TabOrder = 0
  end
  object EditOver: TEdit
    Left = 90
    Top = 16
    Width = 120
    Height = 21
    TabOrder = 1
  end
  object EditApart: TEdit
    Left = 80
    Top = 200
    Width = 120
    Height = 21
    TabOrder = 2
  end
  object MemoOver: TMemo
    Left = 300
    Top = 8
    Width = 200
    Height = 100
    TabOrder = 3
  end
  object ButtonGo: TButton
    Left = 400
    Top = 50
    Width = 75
    Height = 25
    Caption = '&Go'
    TabOrder = 4
  end
  object ButtonGone: TButton
    Left = 300
    Top = 150
    Width = 75
    Height = 25
    Caption = 'A&gain'
    TabOrder = 5
  end
  object ButtonWired: TButton
    Left = 400
    Top = 150
    Width = 75
    Height = 25
    Caption = '&Wired'
    TabOrder = 6
    OnClick = ButtonWiredClick
  end
  object ButtonClose: TButton
    Left = 500
    Top = 150
    Width = 75
    Height = 25
    Caption = 'Close'
    ModalResult = 2
    TabOrder = 7
  end
  object PanelLeft: TPanel
    Left = 8
    Top = 250
    Width = 200
    Height = 100
    TabOrder = 8
  end
  object PanelRight: TPanel
    Left = 150
    Top = 300
    Width = 200
    Height = 100
    TabOrder = 9
  end
  object EditHint: TEdit
    Left = 400
    Top = 250
    Width = 120
    Height = 21
    Hint = 'Never seen'
    ParentShowHint = False
    ShowHint = False
    TabOrder = 10
  end
  object ButtonHint: TButton
    Left = 400
    Top = 280
    Width = 75
    Height = 25
    Hint = 'Never seen'
    Caption = 'Hint'
    ParentShowHint = False
    TabOrder = 11
    OnClick = ButtonWiredClick
  end
  object CheckHint: TCheckBox
    Left = 400
    Top = 310
    Width = 97
    Height = 17
    Hint = 'Never seen'
    Caption = 'Check'
    TabOrder = 12
  end
  object EditHintShown: TEdit
    Left = 400
    Top = 340
    Width = 120
    Height = 21
    Hint = 'Seen'
    ParentShowHint = False
    ShowHint = True
    TabOrder = 13
  end
  object MainMenu1: TMainMenu
    Left = 600
    Top = 300
    object MenuFile: TMenuItem
      Caption = '&File'
      object MenuOpen: TMenuItem
        Caption = '&Open'
        ShortCut = 16463
        OnClick = ButtonWiredClick
      end
      object MenuPrint: TMenuItem
        Caption = 'O&ptions'
        ShortCut = 16463
        OnClick = ButtonWiredClick
      end
      object MenuCopy: TMenuItem
        Caption = '&Paste'
        ShortCut = 16451
        OnClick = ButtonWiredClick
      end
      object MenuPaste: TMenuItem
        Caption = 'Other'
        ShortCut = 16451
        OnClick = ButtonWiredClick
      end
      object MenuNothing: TMenuItem
        Caption = 'Nothing'
        ShortCut = 16452
      end
    end
  end
end
