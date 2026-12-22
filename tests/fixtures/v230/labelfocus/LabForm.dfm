object LabForm: TLabForm
  Left = 0
  Caption = 'Labels'
  object lblFire1: TLabel
    Caption = '&Name'
  end
  object lblFire2: TcxLabel
    Caption = 'Customer &No.'
  end
  object lblFire3: TLabel
    Caption = 'Save && &Close'
  end
  object lblFocus: TLabel
    Caption = '&Name'
    FocusControl = edtName
  end
  object lblLiteral: TLabel
    Caption = 'Tom && Jerry'
  end
  object lblNoAccel: TLabel
    Caption = 'Plain'
  end
  object lblOff: TLabel
    Caption = '&Name'
    ShowAccelChar = False
  end
  object lblHidden: TLabel
    Caption = '&Name'
    Visible = False
  end
  object lblFocusCx: TcxLabel
    Caption = '&Name'
    FocusControl = edtName
  end
  object btnOther: TButton
    Caption = '&Close'
  end
  object edtName: TEdit
    Text = 'x'
  end
end
