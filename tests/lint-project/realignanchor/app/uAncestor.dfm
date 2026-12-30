object AncestorForm: TAncestorForm
  Left = 0
  Top = 0
  Caption = 'AncestorForm'
  ClientHeight = 80
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object PanelBase: TPanel
    Left = 8
    Top = 8
    Width = 600
    Height = 30
    BevelOuter = bvNone
    object HitBase: TcxLabel
      Left = 300
      Top = 6
      Width = 60
      Height = 17
      AutoSize = False
      Caption = 'Customer number of the last order'
      Properties.Alignment.Horz = taRightJustify
      AnchorX = 360
    end
  end
end
