object GrowForm: TGrowForm
  Left = 0
  Top = 0
  Caption = 'GrowForm form'
  ClientHeight = 120
  ClientWidth = 240
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object HitGrow: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Customer number of the last order'
  end
  object EdGrow: TEdit
    Left = 72
    Top = 6
    Width = 160
    Height = 21
    TabOrder = 0
  end
  object PanelBottom: TPanel
    Left = 0
    Top = 80
    Width = 240
    Height = 40
    Align = alBottom
    TabOrder = 1
    object BtnRight: TButton
      Left = 157
      Top = 8
      Width = 75
      Height = 25
      Anchors = [akTop, akRight]
      Caption = 'Close'
      TabOrder = 0
    end
    object EdStretch: TEdit
      Left = 8
      Top = 10
      Width = 140
      Height = 21
      TabOrder = 0
      Anchors = [akLeft, akTop, akRight]
    end
  end
end
