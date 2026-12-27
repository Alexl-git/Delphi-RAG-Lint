object MixedFonts: TMixedFonts
  ClientHeight = 400
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  object FontLabel1: TLabel
    Left = 8
    Top = 20
    Width = 80
    Height = 13
    Caption = 'Field 1'
  end
  object FontLabel2: TLabel
    Left = 8
    Top = 40
    Width = 80
    Height = 13
    Caption = 'Field 2'
  end
  object FontLabel3: TLabel
    Left = 8
    Top = 60
    Width = 80
    Height = 13
    Caption = 'Field 3'
  end
  object OddLabel: TLabel
    Left = 8
    Top = 100
    Width = 80
    Height = 13
    Caption = 'Another font'
    Font.Height = -11
    Font.Name = 'Times New Roman'
    ParentFont = False
  end
end
