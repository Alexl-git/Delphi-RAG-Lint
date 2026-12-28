object NeverForm: TNeverForm
  Left = 100
  Top = 100
  BorderStyle = bsDialog
  Caption = 'Dialog'
  Position = poScreenCenter
  Menu = MainMenu
  OnShow = FormShow
  ClientHeight = 300
  ClientWidth = 400
  PixelsPerInch = 96
  TextHeight = 13
  object HitOff: TButton
    Left = 10
    Top = 10
    Width = 75
    Height = 25
    Caption = 'Print'
    Enabled = False
    TabOrder = 0
    OnClick = OffClick
  end
  object HitHidden: TPanel
    Left = 10
    Top = 50
    Width = 100
    Height = 50
    TabOrder = 1
    Visible = False
    object Inner: TButton
      Left = 5
      Top = 5
      Width = 75
      Height = 25
      Caption = 'Old'
      Visible = False
      OnClick = OffClick
    end
  end
  object HitList: TListBox
    Left = 150
    Top = 50
    Width = 100
    Height = 50
    Enabled = False
    TabOrder = 2
  end
  object OkNamed: TButton
    Left = 10
    Top = 110
    Width = 75
    Height = 25
    Caption = 'Save'
    Enabled = False
    TabOrder = 3
    OnClick = OffClick
  end
  object OkGrey: TLabel
    Left = 10
    Top = 150
    Width = 75
    Height = 13
    Caption = 'Options'
    Enabled = False
  end
  object OkNoHandler: TButton
    Left = 10
    Top = 170
    Width = 75
    Height = 25
    Caption = 'Nothing'
    Enabled = False
    TabOrder = 4
  end
  object MainMenu: TMainMenu
    Left = 300
    Top = 10
    object HitItem: TMenuItem
      Caption = 'Export'
      Enabled = False
      OnClick = OffClick
    end
    object OkShortcut: TMenuItem
      Caption = 'Next'
      ShortCut = 117
      Visible = False
      OnClick = OffClick
    end
    object OkHeading: TMenuItem
      Caption = 'Tools'
      Enabled = False
    end
  end
  object OkOldLabel: TLabel
    Left = 8
    Top = 200
    Width = 60
    Height = 13
    Caption = 'Old'
    Visible = False
  end
  object OkReadMe: TMemo
    Left = 8
    Top = 220
    Width = 120
    Height = 40
    Enabled = False
    Lines.Strings = (
      'Read this first.')
  end
end
