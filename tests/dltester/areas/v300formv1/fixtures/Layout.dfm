object LayoutForm: TLayoutForm
  Left = 120
  Top = 80
  Caption = 'Layout'
  ClientHeight = 460
  ClientWidth = 640
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  TextHeight = 13
  object TitleLabel: TLabel
    Left = 8
    Top = 6
    Width = 61
    Height = 13
    Caption = 'It'#39's a title'
  end
  object TopPanel: TPanel
    Left = 0
    Top = 24
    Width = 640
    Height = 60
    Align = alTop
    BevelInner = bvLowered
    BevelWidth = 2
    BorderWidth = 3
    Padding.Left = 4
    TabOrder = 0
    object PanelEdit: TEdit
      Left = 16
      Top = 20
      Width = 121
      Height = 21
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 0
    end
    object PanelButton: TButton
      Left = 540
      Top = 18
      Width = 75
      Height = 25
      Anchors = [akTop, akRight]
      Caption = 'Go'
      TabOrder = 1
    end
  end
  object FramedPanel: TPanel
    Left = 8
    Top = 92
    Width = 120
    Height = 50
    BevelOuter = bvNone
    BorderStyle = bsSingle
    TabOrder = 1
    object FramedLabel: TLabel
      Left = 10
      Top = 12
      Width = 30
      Height = 13
      Caption = 'Inside'
    end
  end
  object FlatPanel: TPanel
    Left = 136
    Top = 92
    Width = 120
    Height = 50
    BevelOuter = bvNone
    BorderStyle = bsSingle
    Ctl3D = False
    ParentCtl3D = False
    TabOrder = 2
    object FlatLabel: TLabel
      Left = 10
      Top = 12
      Width = 30
      Height = 13
      Caption = 'Inside'
    end
  end
  object SmallScroll: TScrollBox
    Left = 264
    Top = 92
    Width = 100
    Height = 50
    TabOrder = 3
    object SmallEdit: TEdit
      Left = 4
      Top = 4
      Width = 60
      Height = 21
      TabOrder = 0
    end
  end
  object FullScroll: TScrollBox
    Left = 372
    Top = 92
    Width = 100
    Height = 50
    TabOrder = 4
    object FullEdit: TEdit
      Left = 4
      Top = 4
      Width = 160
      Height = 21
      TabOrder = 0
    end
  end
  object HiddenGroup: TGroupBox
    Left = 480
    Top = 92
    Width = 150
    Height = 50
    Caption = 'Hidden'
    TabOrder = 5
    Visible = False
    object HiddenCheck: TCheckBox
      Left = 8
      Top = 20
      Width = 97
      Height = 17
      Caption = 'Check'
      TabOrder = 0
    end
  end
  object Tabs: TPageControl
    Left = 8
    Top = 150
    Width = 200
    Height = 120
    ActivePage = SecondSheet
    TabOrder = 6
    object FirstSheet: TTabSheet
      Caption = 'First'
      object FirstEdit: TEdit
        Left = 10
        Top = 10
        Width = 80
        Height = 21
        TabOrder = 0
      end
    end
    object SecondSheet: TTabSheet
      Caption = 'Second'
      object SecondEdit: TEdit
        Left = 10
        Top = 10
        Width = 80
        Height = 21
        TabOrder = 0
      end
    end
    object SecretSheet: TTabSheet
      Caption = 'Secret'
      TabVisible = False
      object SecretEdit: TEdit
        Left = 10
        Top = 10
        Width = 80
        Height = 21
        TabOrder = 0
      end
    end
  end
  object LeftTabs: TPageControl
    Left = 216
    Top = 150
    Width = 200
    Height = 120
    TabOrder = 7
    TabPosition = tpLeft
    object LeftSheet: TTabSheet
      Caption = 'Left'
      object LeftEdit: TEdit
        Left = 10
        Top = 10
        Width = 80
        Height = 21
        TabOrder = 0
      end
    end
  end
  object SkinTabs: TcxPageControl
    Left = 424
    Top = 150
    Width = 200
    Height = 120
    TabOrder = 8
    Properties.ActivePage = SkinSheet
    ClientRectBottom = 116
    ClientRectLeft = 4
    ClientRectRight = 196
    ClientRectTop = 24
    object SkinSheet: TcxTabSheet
      Caption = 'Skin'
      ImageIndex = 0
      object SkinLabel: TcxLabel
        Left = 12
        Top = 14
        Caption = 'No size stored'
      end
    end
  end
  object Book: TNotebook
    Left = 8
    Top = 280
    Width = 150
    Height = 100
    PageIndex = 1
    TabOrder = 9
    object TPage
      Left = 0
      Top = 0
      Caption = 'One'
      object BookEdit: TEdit
        Left = 8
        Top = 8
        Width = 60
        Height = 21
        TabOrder = 0
      end
    end
    object TPage
      Left = 0
      Top = 0
      Caption = 'Two'
      object BookMemo: TEdit
        Left = 8
        Top = 8
        Width = 60
        Height = 21
        TabOrder = 0
      end
    end
  end
  object Rows: TDBCtrlGrid
    Left = 170
    Top = 280
    Width = 217
    Height = 100
    PanelHeight = 50
    PanelWidth = 200
    TabOrder = 10
    RowCount = 2
    object RowEdit: TEdit
      Left = 6
      Top = 10
      Width = 90
      Height = 21
      TabOrder = 0
    end
  end
  object StrangeBox: TAcmeBox
    Left = 400
    Top = 280
    Width = 100
    Height = 60
    object StrangeEdit: TEdit
      Left = 5
      Top = 5
      Width = 50
      Height = 21
      TabOrder = 0
    end
  end
  object StrangePart: TAcmePart
    Left = 520
    Top = 300
  end
  object Clock: TTimer
    Left = 560
    Top = 300
  end
  object Paper: TAcmeReport
    Left = 510
    Top = 280
    Width = 100
    Height = 60
    object PaperLabel: TLabel
      Left = 5
      Top = 5
      Width = 50
      Height = 13
      Caption = 'Paper'
    end
  end
  object BodyPanel: TPanel
    Left = 0
    Top = 390
    Width = 640
    Height = 50
    Align = alClient
    TabOrder = 11
    object SidePanel: TPanel
      Left = 1
      Top = 1
      Width = 100
      Height = 48
      Align = alLeft
      TabOrder = 0
    end
    object LimitedPanel: TPanel
      Left = 101
      Top = 1
      Width = 538
      Height = 48
      Align = alClient
      Constraints.MaxHeight = 48
      TabOrder = 1
    end
  end
  object Status: TStatusBar
    Left = 0
    Top = 440
    Width = 640
    Height = 20
    Panels = <
      item
        Width = 50
      end>
  end
end
