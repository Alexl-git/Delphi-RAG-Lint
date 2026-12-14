object frmHkMain: TfrmHkMain
  Left = 0
  Top = 0
  Caption = 'Hook Forms'
  ClientHeight = 100
  ClientWidth = 200
  OnCreate = FormCreate
  object btnEdit: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Edit Plan'
    TabOrder = 0
    OnClick = btnEditClick
  end
  object btnView: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'View Plan'
    TabOrder = 1
    OnClick = btnViewClick
  end
end