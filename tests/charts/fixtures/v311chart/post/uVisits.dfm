object frmVisits: TfrmVisits
  Left = 0
  Top = 0
  Caption = 'Visits'
  ClientHeight = 200
  ClientWidth = 400
  OnCreate = FormCreate
  TextHeight = 15
  object btnSave: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Save'
    TabOrder = 0
    OnClick = btnSaveClick
  end
  object qryVisits: TFDQuery
    AfterPost = qryVisitsAfterPost
    Left = 240
    Top = 8
  end
end
