object ContrastForm: TContrastForm
  ClientHeight = 400
  ClientWidth = 600
  Font.Height = -11
  Font.Name = 'Tahoma'
  OnShow = FormShow
  object HitYellow: TLabel
    Left = 8
    Top = 8
    Width = 80
    Height = 13
    Caption = 'Overdue'
    Font.Color = clYellow
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object HitDark: TPanel
    Left = 8
    Top = 30
    Width = 200
    Height = 60
    Color = clNavy
    ParentBackground = False
    object HitOnDark: TLabel
      Left = 8
      Top = 8
      Width = 80
      Height = 13
      Caption = 'Customer'
    end
  end
  object HitBox: TEdit
    Left = 8
    Top = 100
    Width = 80
    Height = 21
    Color = clAqua
    Font.Color = clWhite
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkRed: TLabel
    Left = 8
    Top = 130
    Width = 80
    Height = 13
    Caption = 'Error'
    Font.Color = clRed
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkCode: TLabel
    Left = 8
    Top = 150
    Width = 80
    Height = 13
    Caption = 'State'
    Font.Color = clYellow
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkPicture: TImage
    Left = 200
    Top = 100
    Width = 200
    Height = 100
  end
  object OkOnPicture: TLabel
    Left = 210
    Top = 120
    Width = 80
    Height = 13
    Caption = 'Welcome'
    Font.Color = clWhite
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
    Transparent = True
  end
  object OkSign: TLabel
    Left = 8
    Top = 170
    Width = 80
    Height = 13
    Caption = '*'
    Font.Color = clYellow
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkThemed: TPanel
    Left = 8
    Top = 190
    Width = 200
    Height = 40
    Color = clNavy
    object OkOnThemed: TLabel
      Left = 8
      Top = 8
      Width = 80
      Height = 13
      Caption = 'Either'
    end
  end
  object OkNone: TLabel
    Left = 8
    Top = 240
    Width = 80
    Height = 13
    Caption = 'No colour'
    Font.Color = clNone
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
  object OkWhiteBox: TEdit
    Left = 8
    Top = 260
    Width = 80
    Height = 21
    Color = clWhite
  end
end
