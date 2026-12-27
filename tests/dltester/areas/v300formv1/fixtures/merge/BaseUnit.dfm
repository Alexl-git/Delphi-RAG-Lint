object BaseForm: TBaseForm
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Base'
  ClientHeight = 200
  ClientWidth = 300
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  TextHeight = 13
  object BasePanel: TPanel
    Left = 0
    Top = 0
    Width = 300
    Height = 40
    Align = alTop
    TabOrder = 0
    object BaseButton: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = 'Base'
      TabOrder = 0
    end
    object MovedButton: TButton
      Left = 90
      Top = 8
      Width = 75
      Height = 25
      Caption = 'Moved'
      TabOrder = 1
    end
  end
  inline BasePart: TPartFrame
    Left = 10
    Top = 50
    Width = 160
    Height = 60
    TabOrder = 1
  end
end
