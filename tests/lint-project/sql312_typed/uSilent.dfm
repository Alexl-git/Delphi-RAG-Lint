object FormSilent: TFormSilent
  Left = 0
  Top = 0
  Caption = 'Silent'
  object edtName: TEdit
    Left = 8
    Top = 8
  end
  object edtNumber: TEdit
    Left = 8
    Top = 8
    NumbersOnly = True
  end
  object edtShown: TEdit
    Left = 8
    Top = 8
    ReadOnly = True
  end
  object edtKeys: TEdit
    Left = 8
    Top = 8
    OnKeyPress = edtKeysKeyPress
  end
  object edtEnter: TEdit
    Left = 8
    Top = 8
    OnKeyPress = edtEnterKeyPress
  end
  object cmbPick: TComboBox
    Left = 8
    Top = 72
    Style = csDropDownList
  end
  object cxPick: TcxComboBox
    Left = 8
    Top = 104
    Properties.DropDownListStyle = lsFixedList
  end
  object cxLookup: TcxLookupComboBox
    Left = 8
    Top = 136
  end
  object cxImage: TcxImageComboBox
    Left = 8
    Top = 136
  end
  object cxDate: TcxDateEdit
    Left = 8
    Top = 136
  end
  object dbLookup: TDBLookupComboBox
    Left = 8
    Top = 136
  end
  object lblName: TLabel
    Left = 8
    Top = 136
  end
  object Mystery1: TMysteryEdit
    Left = 8
    Top = 136
  end
  object Memo1: TMemo
    Left = 8
    Top = 168
  end
  object Query1: TQuery
  end
  object Table1: TQuery
  end
end