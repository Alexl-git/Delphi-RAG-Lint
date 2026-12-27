object GridForm: TGridForm
  ClientHeight = 400
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Grid: TDBCtrlGrid
    Left = 0
    Top = 0
    Width = 320
    Height = 300
    PanelHeight = 100
    PanelWidth = 303
    object HitPanelLow: TEdit
      Left = 8
      Top = 90
      Width = 100
      Height = 21
    end
    object HitPanelWide: TEdit
      Left = 250
      Top = 8
      Width = 100
      Height = 21
    end
    object OkInPanel: TEdit
      Left = 8
      Top = 8
      Width = 100
      Height = 21
    end
  end
  object Usual: TDBCtrlGrid
    Left = 340
    Top = 0
    Width = 217
    Height = 216
    object HitUsual: TEdit
      Left = 8
      Top = 60
      Width = 100
      Height = 21
    end
    object OkUsual: TEdit
      Left = 8
      Top = 8
      Width = 100
      Height = 21
    end
  end
end
