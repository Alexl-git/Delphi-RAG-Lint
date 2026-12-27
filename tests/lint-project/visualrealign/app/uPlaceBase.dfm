object PlaceBase: TPlaceBase
  Left = 0
  Top = 0
  Caption = 'PlaceBase form'
  ClientHeight = 120
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object PanelBase: TPanel
    Left = 0
    Top = 64
    Width = 400
    Height = 40
    TabOrder = 1
    object HitBase: TLabel
      Left = 8
      Top = 8
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object EdBase: TEdit
      Left = 72
      Top = 6
      Width = 100
      Height = 21
      TabOrder = 0
    end
  end
  object HitBeside: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Customer number of the last order'
  end
  object EdMore: TEdit
    Left = 474
    Top = 36
    Width = 40
    Height = 21
    TabOrder = 0
  end
end
