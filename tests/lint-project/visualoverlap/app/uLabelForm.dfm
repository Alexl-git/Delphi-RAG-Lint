object LabelForm: TLabelForm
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
  object HitLength: TLabel
    Left = 8
    Top = 10
    Width = 105
    Height = 13
    Caption = 'Name of the customer'
  end
  object EditLength: TEdit
    Left = 60
    Top = 8
    Width = 120
    Height = 21
  end
  object HitFont: TLabel
    Left = 8
    Top = 48
    Width = 50
    Height = 23
    Caption = 'Name'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -19
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
  end
  object EditFont: TEdit
    Left = 44
    Top = 48
    Width = 120
    Height = 21
  end
  object HitPlace: TLabel
    Left = 80
    Top = 84
    Width = 27
    Height = 13
    Caption = 'Name'
  end
  object EditPlace: TEdit
    Left = 60
    Top = 90
    Width = 120
    Height = 21
  end
  object HitFixed: TLabel
    Left = 8
    Top = 130
    Width = 100
    Height = 13
    AutoSize = False
    Caption = 'Name of the customer'
  end
  object EditFixed: TEdit
    Left = 60
    Top = 128
    Width = 120
    Height = 21
  end
  object OkCutBefore: TLabel
    Left = 8
    Top = 170
    Width = 50
    Height = 13
    AutoSize = False
    Caption = 'Name of the customer'
  end
  object EditCutBefore: TEdit
    Left = 57
    Top = 168
    Width = 120
    Height = 21
  end
  object OkEmptyPart: TLabel
    Left = 8
    Top = 210
    Width = 160
    Height = 13
    AutoSize = False
    Caption = 'Name'
  end
  object EditEmptyPart: TEdit
    Left = 60
    Top = 208
    Width = 120
    Height = 21
  end
  object OkBelowLetters: TLabel
    Left = 60
    Top = 236
    Width = 27
    Height = 13
    Caption = 'Name'
  end
  object EditBelowLetters: TEdit
    Left = 60
    Top = 247
    Width = 120
    Height = 21
  end
  object HitOnText: TLabel
    Left = 8
    Top = 290
    Width = 84
    Height = 13
    Caption = 'Delivery address'
  end
  object OtherText: TLabel
    Left = 60
    Top = 290
    Width = 60
    Height = 13
    Caption = 'Postal code'
  end
  object OkHiddenOther: TLabel
    Left = 8
    Top = 330
    Width = 105
    Height = 13
    Caption = 'Name of the customer'
  end
  object EditHidden: TEdit
    Left = 60
    Top = 328
    Width = 120
    Height = 21
    Visible = False
  end
  object OkSwitchedOther: TLabel
    Left = 8
    Top = 370
    Width = 105
    Height = 13
    Caption = 'Name of the customer'
  end
  object EditSwitched: TEdit
    Left = 60
    Top = 368
    Width = 120
    Height = 21
  end
  object OkMoved: TLabel
    Left = 8
    Top = 410
    Width = 105
    Height = 13
    Caption = 'Name of the customer'
  end
  object EditMoved: TEdit
    Left = 60
    Top = 408
    Width = 120
    Height = 21
  end
  object OkPlaceHolderText: TLabel
    Left = 8
    Top = 450
    Width = 105
    Height = 13
    Caption = 'OkPlaceHolderText'
  end
  object EditPlaceHolder: TEdit
    Left = 60
    Top = 448
    Width = 120
    Height = 21
  end
  object HitOnBevel: TLabel
    Left = 8
    Top = 490
    Width = 105
    Height = 13
    Caption = 'Name of the customer'
  end
  object Bevel: TBevel
    Left = 60
    Top = 480
    Width = 120
    Height = 40
  end
  object OkWhollyUnder: TLabel
    Left = 300
    Top = 12
    Width = 27
    Height = 13
    Caption = 'Name'
  end
  object EditWholly: TEdit
    Left = 280
    Top = 8
    Width = 120
    Height = 21
  end
  object Pages: TPageControl
    Left = 400
    Top = 200
    Width = 300
    Height = 200
    object SheetOne: TTabSheet
      Left = 4
      Top = 24
      Width = 292
      Height = 172
      object OkOtherPage: TLabel
        Left = 8
        Top = 10
        Width = 105
        Height = 13
        Caption = 'Name of the customer'
      end
    end
    object SheetTwo: TTabSheet
      Left = 4
      Top = 24
      Width = 292
      Height = 172
      object EditOtherPage: TEdit
        Left = 60
        Top = 8
        Width = 120
        Height = 21
      end
    end
  end
end
