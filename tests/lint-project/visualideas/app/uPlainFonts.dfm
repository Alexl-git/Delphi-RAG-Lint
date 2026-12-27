object PlainFonts: TPlainFonts
  ClientHeight = 400
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object PlainLabel1: TLabel
    Left = 8
    Top = 20
    Width = 80
    Height = 13
    Caption = 'Field 1'
  end
  object PlainLabel2: TLabel
    Left = 8
    Top = 40
    Width = 80
    Height = 13
    Caption = 'Field 2'
  end
  object PlainLabel3: TLabel
    Left = 8
    Top = 60
    Width = 80
    Height = 13
    Caption = 'Field 3'
  end
  object SignLabel: TLabel
    Left = 8
    Top = 100
    Width = 80
    Height = 13
    Caption = 'a'
    Font.Height = -11
    Font.Name = 'Wingdings'
    ParentFont = False
  end
  object CodeEdit: TEdit
    Left = 8
    Top = 120
    Width = 80
    Height = 21
    Font.Height = -11
    Font.Name = 'Courier New'
    ParentFont = False
  end
  object TitleLabel: TLabel
    Left = 8
    Top = 150
    Width = 80
    Height = 24
    Caption = 'Title'
    Font.Height = -19
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
  end
end
