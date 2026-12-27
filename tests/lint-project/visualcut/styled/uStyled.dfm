object StyledForm: TStyledForm
  Left = 0
  Top = 0
  Caption = 'StyledForm form'
  ClientHeight = 600
  ClientWidth = 640
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object OkStyled: TcxLabel
    Left = 8
    Top = 8
    AutoSize = False
    Caption = 'Customer number of the last order'
    Height = 17
    Width = 60
  end
  object HitOwnStyle: TcxLabel
    Left = 8
    Top = 28
    AutoSize = False
    Caption = 'Customer number of the last order'
    ParentFont = False
    Style.Font.Charset = DEFAULT_CHARSET
    Style.Font.Color = clWindowText
    Style.Font.Height = -11
    Style.Font.Name = 'Tahoma'
    Style.Font.Style = []
    Height = 17
    Width = 60
  end
  object DefaultStyle: TcxDefaultEditStyleController
    Style.Font.Name = 'Arial'
    Left = 400
    Top = 8
  end
end
