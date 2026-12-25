object AskForm: TAskForm
  Left = 0
  Top = 0
  HelpContext = 10
  Caption = 'Ask'
  ClientHeight = 200
  ClientWidth = 300
  object btnGo: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    HelpContext = 20
    Caption = '&Go'
    TabOrder = 0
    OnClick = btnGoClick
  end
  object btnStop: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    HelpContext = 20
    Caption = '&Stop'
    TabOrder = 1
  end
  object edtName: TEdit
    Left = 8
    Top = 80
    Width = 100
    Height = 21
    HelpType = htKeyword
    HelpKeyword = 'person name'
    TabOrder = 2
  end
end