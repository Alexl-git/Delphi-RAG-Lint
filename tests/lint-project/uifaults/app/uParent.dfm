object ParentForm: TParentForm
  Caption = 'Orders'
  ClientHeight = 100
  ClientWidth = 200
  Position = poScreenCenter
  object OkPrint: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    OnClick = OkPrintClick
  end
end
