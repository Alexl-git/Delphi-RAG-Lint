object GridForm: TGridForm
  Left = 0
  Top = 0
  Caption = 'GridForm form'
  ClientHeight = 240
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object Grid: TDBCtrlGrid
    Left = 8
    Top = 8
    Width = 217
    Height = 80
    ColCount = 1
    PanelHeight = 40
    PanelWidth = 200
    TabOrder = 0
    RowCount = 2
    object HitGrid: TLabel
      Left = 8
      Top = 8
      Width = 60
      Height = 13
      AutoSize = False
      Caption = 'Customer number of the last order'
    end
    object EdGrid: TDBEdit
      Left = 72
      Top = 6
      Width = 120
      Height = 21
      TabOrder = 0
    end
  end
end
