object frmDialog: TfrmDialog
  Left = 200
  Top = 108
  Width = 300
  Height = 200
  Caption = 'Dialog'
  OnActivate = FormActivate
  OnClose = FormClose
  OnCloseQuery = FormCloseQuery
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnHide = FormHide
  OnShow = FormShow
  object btnOk: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'OK'
    OnClick = btnOkClick
  end
end
