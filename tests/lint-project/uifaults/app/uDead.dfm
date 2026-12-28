object DeadForm: TDeadForm
  Caption = 'Orders'
  ClientHeight = 300
  ClientWidth = 400
  Menu = OkMenu
  Position = poScreenCenter
  object OkAdd: TButton
    Left = 8
    Top = 8
    Width = 120
    Height = 25
    Caption = 'Add'
    OnClick = OkAddClick
  end
  object OkClose: TButton
    Left = 8
    Top = 40
    Width = 120
    Height = 25
    Caption = 'Close'
    ModalResult = 2
  end
  object OkMoved: TButton
    Left = 8
    Top = 72
    Width = 120
    Height = 25
    Caption = 'Move'
  end
  object HitButton: TButton
    Left = 8
    Top = 104
    Width = 120
    Height = 25
    Caption = 'Send'
  end
  object OkHelpText: TMemo
    Left = 160
    Top = 8
    Width = 200
    Height = 60
    Lines.Strings = (
      'Send writes the orders to the file.')
  end
  object OkNote: TEdit
    Left = 160
    Top = 80
    Width = 200
    Height = 21
    ReadOnly = True
    Text = 'Only orders of today'
  end
  object Memo1: TMemo
    Left = 160
    Top = 110
    Width = 200
    Height = 60
    Lines.Strings = (
      'Memo1')
  end
  object OkMenu: TMainMenu
    Left = 300
    Top = 200
    object OkFile: TMenuItem
      Caption = 'File'
      object OkOpen: TMenuItem
        Caption = 'Open'
        OnClick = OkAddClick
      end
      object OkLine: TMenuItem
        Caption = '-'
      end
      object OkBySize: TMenuItem
        AutoCheck = True
        Caption = 'By size'
        RadioItem = True
      end
      object HitByName: TMenuItem
        Caption = 'By name'
        RadioItem = True
      end
      object HitPrint: TMenuItem
        Caption = 'Print'
      end
    end
  end
end
