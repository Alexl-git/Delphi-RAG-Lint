object frmReport: TfrmReport
  Left = 0
  Top = 0
  Caption = 'Sales report'
  ClientHeight = 400
  ClientWidth = 560
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poOwnerFormCenter
  TextHeight = 15
  object memReport: TMemo
    Left = 8
    Top = 8
    Width = 544
    Height = 344
    Anchors = [akLeft, akTop, akRight, akBottom]
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Consolas'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    ScrollBars = ssBoth
    TabOrder = 0
    WordWrap = False
  end
  object btnSaveReport: TButton
    Left = 392
    Top = 364
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Caption = 'Save...'
    TabOrder = 1
    OnClick = btnSaveReportClick
  end
  object btnClose: TButton
    Left = 477
    Top = 364
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Close'
    Default = True
    ModalResult = 8
    TabOrder = 2
  end
  object dlgSave: TSaveDialog
    DefaultExt = 'txt'
    Filter = 'Text|*.txt'
    Left = 16
    Top = 360
  end
end
