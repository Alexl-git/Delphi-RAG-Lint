inherited ChildForm: TChildForm
  Caption = 'Child'
  OnClick = ChildClick
  inherited OkCaption: TLabel
    Caption = 'Child caption'
  end
  object OkOnlyInChild: TLabel
    Left = 8
    Top = 120
    Width = 40
    Height = 13
    Caption = 'Child only'
  end
end
