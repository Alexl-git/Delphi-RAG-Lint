object RefuseForm: TRefuseForm
  Left = 0
  Top = 0
  Caption = 'RefuseForm form'
  ClientHeight = 620
  ClientWidth = 800
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object PanelUnknown: TPanel
    Left = 8
    Top = 4
    Width = 400
    Height = 46
    BevelOuter = bvNone
    TabOrder = 0
    object HitUnknown: TLabel
      Left = 8
      Top = 6
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object Thing: TMyThing
      Left = 72
      Top = 4
      Width = 100
      Height = 21
    end
  end
  object PanelAcross: TPanel
    Left = 8
    Top = 54
    Width = 400
    Height = 46
    BevelOuter = bvNone
    TabOrder = 1
    object HitAcross: TLabel
      Left = 8
      Top = 4
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object EdAcross: TEdit
      Left = 72
      Top = 2
      Width = 100
      Height = 21
      TabOrder = 0
    end
    object EdBelow: TEdit
      Left = 8
      Top = 25
      Width = 380
      Height = 21
      TabOrder = 0
    end
  end
  object Pages: TPageControl
    Left = 420
    Top = 4
    Width = 200
    Height = 60
    ActivePage = Sheet
    TabOrder = 20
    object Sheet: TTabSheet
      Caption = 'Page'
      object HitSheet: TLabel
        Left = 4
        Top = 6
        Width = 60
        Height = 13
        AutoSize = False
        Caption = 'Customer number of the last order'
      end
      object EdSheet: TEdit
        Left = 68
        Top = 4
        Width = 118
        Height = 21
        TabOrder = 0
      end
    end
  end
  object Flow: TFlowPanel
    Left = 420
    Top = 74
    Width = 200
    Height = 40
    TabOrder = 21
    object HitFlow: TLabel
      Left = 1
      Top = 1
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
  end
  object PanelDocked: TPanel
    Left = 8
    Top = 104
    Width = 400
    Height = 46
    BevelOuter = bvNone
    TabOrder = 2
    object HitDocked: TLabel
      Left = 0
      Top = 0
      Width = 60
      Height = 46
      AutoSize = False
      Caption = 'Customer number of the last order'
      Align = alCustom
    end
  end
  object PanelTied: TPanel
    Left = 8
    Top = 154
    Width = 400
    Height = 46
    BevelOuter = bvNone
    TabOrder = 3
    object HitTied: TLabel
      Left = 8
      Top = 6
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object CxTied: TcxLabel
      Left = 72
      Top = 6
      Width = 100
      Height = 17
      AutoSize = False
      Caption = 'Value'
      AnchorX = 122
    end
  end
  object PanelSize: TPanel
    Left = 8
    Top = 204
    Width = 400
    Height = 46
    BevelOuter = bvNone
    TabOrder = 4
    object EdHigh: TEdit
      Left = 8
      Top = 2
      Width = 100
      TabOrder = 0
    end
    object HitSize: TLabel
      Left = 12
      Top = 28
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
  end
  object PanelStart: TPanel
    Left = 8
    Top = 254
    Width = 400
    Height = 46
    BevelOuter = bvNone
    TabOrder = 5
    object EdStart: TEdit
      Left = 4
      Top = 4
      Width = 60
      Height = 21
      TabOrder = 0
    end
    object HitStart: TLabel
      Left = 20
      Top = 8
      Width = 160
      Height = 13
      Caption = 'Customer number of the last order'
    end
  end
  object PanelNew: TPanel
    Left = 8
    Top = 304
    Width = 400
    Height = 46
    BevelOuter = bvNone
    TabOrder = 6
    object BtnTied: TButton
      Left = 4
      Top = 22
      Width = 50
      Height = 20
      Anchors = [akTop, akRight]
      Caption = 'Go'
      TabOrder = 0
    end
    object BtnStays: TButton
      Left = 56
      Top = 22
      Width = 50
      Height = 20
      Caption = 'Stay'
      TabOrder = 1
    end
    object HitNew: TLabel
      Left = 8
      Top = 4
      Width = 90
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object EdNew: TEdit
      Left = 112
      Top = 0
      Width = 284
      Height = 21
      TabOrder = 0
    end
  end
end
