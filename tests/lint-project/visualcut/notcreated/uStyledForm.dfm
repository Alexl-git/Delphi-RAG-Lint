object StyledForm: TStyledForm
  Left = 0
  Top = 0
  ClientHeight = 200
  ClientWidth = 400
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object HitDefaultStyle: TcxLabel
    Left = 8
    Top = 8
    AutoSize = False
    Caption = 'Customer'
    Height = 40
    Width = 60
  end
  object HitEmptyController: TcxLabel
    Left = 8
    Top = 58
    AutoSize = False
    Caption = 'Customer'
    Style.StyleController = NoFont
    Height = 40
    Width = 60
  end
  object OkOwnController: TcxLabel
    Left = 8
    Top = 108
    AutoSize = False
    Caption = 'Customer'
    Style.StyleController = Small
    Height = 40
    Width = 60
  end
  object OkOwnFont: TcxLabel
    Left = 100
    Top = 8
    AutoSize = False
    Caption = 'Customer'
    ParentFont = False
    Style.Font.Height = -11
    Style.Font.Name = 'Tahoma'
    Height = 40
    Width = 60
  end
  object NoFont: TcxEditStyleController
    Style.Shadow = False
    Left = 300
    Top = 8
  end
  object Small: TcxEditStyleController
    Style.Font.Height = -11
    Style.Font.Name = 'Tahoma'
    Style.IsFontAssigned = True
    Left = 300
    Top = 60
  end
end
