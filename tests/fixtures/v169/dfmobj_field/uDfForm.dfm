object DfForm: TDfForm
  Left = 0
  Top = 0
  Caption = 'DfForm'
  object Button1: TButton
    Left = 8
    Top = 8
    Caption = 'Button1'
    OnClick = Button1Click
  end
  object Panel1: TPanel
    Left = 8
    Top = 40
    object Button2: TButton
      Left = 4
      Top = 4
      Caption = 'Button2'
    end
  end
  object Orphan: TLabel
    Left = 8
    Top = 80
    Caption = 'Orphan'
  end
end