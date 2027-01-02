object frmStart: TfrmStart
  Left = 0
  Top = 0
  Caption = 'frmStart'
  ClientHeight = 300
  ClientWidth = 400
  object Page1: TFormPage
    Left = 8
    Top = 8
    FormName = 'frmOpened'
    ClassToShow = 'TfrmByClass'
  end
  object Book1: TFormBook
    Left = 8
    Top = 40
    Forms.Strings = (
      'frmListed'
      '')
  end
  object Label1: TLabel
    Left = 8
    Top = 80
    Caption = 'frmLost'
  end
end
