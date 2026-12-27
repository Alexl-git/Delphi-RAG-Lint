object BoxForm: TBoxForm
  Left = 0
  Top = 0
  ClientHeight = 700
  ClientWidth = 900
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  PixelsPerInch = 96
  object Upper: TButton
    Left = 8
    Top = 8
    Width = 100
    Height = 25
  end
  object HitStrip: TEdit
    Left = 8
    Top = 28
    Width = 100
    Height = 21
  end
  object Touched: TButton
    Left = 8
    Top = 60
    Width = 100
    Height = 25
  end
  object OkTwoPixels: TEdit
    Left = 8
    Top = 83
    Width = 100
    Height = 21
  end
  object DeepOne: TMemo
    Left = 8
    Top = 120
    Width = 100
    Height = 60
  end
  object OkDeep: TMemo
    Left = 60
    Top = 140
    Width = 100
    Height = 60
  end
  object OkNearDeep: TEdit
    Left = 155
    Top = 150
    Width = 60
    Height = 21
  end
  object Tall: TEdit
    Left = 8
    Top = 220
    Width = 100
    Height = 31
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -19
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
  end
  object HitUnderTall: TEdit
    Left = 8
    Top = 245
    Width = 100
    Height = 21
  end
  object Check: TCheckBox
    Left = 8
    Top = 290
    Width = 130
    Height = 17
    Caption = 'Send the orders today'
  end
  object HitByText: TEdit
    Left = 128
    Top = 288
    Width = 100
    Height = 21
  end
  object Checked: TCheckBox
    Left = 8
    Top = 330
    Width = 130
    Height = 17
    Caption = 'Send'
  end
  object OkByEmptyPart: TEdit
    Left = 130
    Top = 328
    Width = 100
    Height = 21
  end
  object HitSame: TMemo
    Left = 400
    Top = 8
    Width = 100
    Height = 60
  end
  object Same: TMemo
    Left = 402
    Top = 9
    Width = 100
    Height = 60
  end
  object HitHidden: TButton
    Left = 410
    Top = 110
    Width = 75
    Height = 25
  end
  object Cover: TPanel
    Left = 400
    Top = 100
    Width = 200
    Height = 60
  end
  object BackPanel: TPanel
    Left = 400
    Top = 200
    Width = 200
    Height = 60
  end
  object OkOnPanel: TButton
    Left = 410
    Top = 210
    Width = 75
    Height = 25
  end
  object HitHasInside: TMemo
    Left = 400
    Top = 300
    Width = 200
    Height = 60
  end
  object Inside: TButton
    Left = 410
    Top = 310
    Width = 75
    Height = 25
  end
  object OkSwitched: TMemo
    Left = 400
    Top = 400
    Width = 100
    Height = 60
  end
  object Alternative: TMemo
    Left = 400
    Top = 400
    Width = 100
    Height = 60
  end
  object HitTextGone: TLabel
    Left = 420
    Top = 512
    Width = 27
    Height = 13
    Caption = 'Name'
  end
  object OverText: TEdit
    Left = 400
    Top = 508
    Width = 120
    Height = 21
  end
  object Frame: TBevel
    Left = 640
    Top = 8
    Width = 100
    Height = 100
  end
  object OkInBevel: TButton
    Left = 650
    Top = 20
    Width = 75
    Height = 25
  end
  object HitTwice: TMemo
    Left = 640
    Top = 200
    Width = 100
    Height = 60
  end
  object TwiceOne: TMemo
    Left = 640
    Top = 200
    Width = 100
    Height = 60
    Visible = True
  end
  object OkDockedOne: TPanel
    Left = 300
    Top = 600
    Width = 90
    Height = 60
    Align = alClient
  end
  object OkDockedTwo: TPanel
    Left = 300
    Top = 600
    Width = 90
    Height = 60
    Align = alClient
  end
end
