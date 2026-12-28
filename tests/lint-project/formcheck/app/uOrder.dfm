object OrderForm: TOrderForm
  Left = 0
  Top = 0
  Caption = 'Orders'
  ClientHeight = 320
  ClientWidth = 420
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object HitOnForm: TLabel
    Left = 8
    Top = 9
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Customer number of the last order'
  end
  object OkFits: TLabel
    Left = 200
    Top = 9
    Width = 210
    Height = 13
    AutoSize = False
    Caption = 'Customer number of the last order'
  end
  object HitButton: TButton
    Left = 300
    Top = 30
    Width = 75
    Height = 25
    Caption = 'Customer number of the last order'
    TabOrder = 0
  end
  object BoxPanel: TPanel
    Left = 20
    Top = 60
    Width = 200
    Height = 80
    BevelOuter = bvNone
    TabOrder = 1
    object HitInPanel: TLabel
      Left = 11
      Top = 12
      Width = 61
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
  end
  object Pages: TPageControl
    Left = 20
    Top = 150
    Width = 300
    Height = 150
    ActivePage = FirstPage
    Anchors = [akLeft, akTop, akRight, akBottom]
    TabOrder = 2
    object FirstPage: TTabSheet
      Caption = 'First'
      object HitOnFirst: TLabel
        Left = 5
        Top = 6
        Width = 62
        Height = 13
        AutoSize = False
        Caption = 'Customer number of the last order'
      end
    end
    object SecondPage: TTabSheet
      Caption = 'Second'
      ImageIndex = 1
      object HitOnSecond: TLabel
        Left = 7
        Top = 8
        Width = 63
        Height = 13
        AutoSize = False
        Caption = 'Customer number of the last order'
      end
    end
  end
end
