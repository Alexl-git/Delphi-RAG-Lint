inherited frmKid: TfrmKid
  Caption = 'Kid'
  object lblLot: TLabel [0]
    Left = 10
    Top = 13
    Width = 60
    Height = 13
    Caption = '&Lot number:'
  end
  object lblHrs: TLabel [1]
    Left = 222
    Top = 43
    Width = 20
    Height = 13
    Caption = 'Hrs.'
  end
  object lblPlace: TLabel [2]
    Left = 300
    Top = 80
    Width = 70
    Height = 13
    Caption = 'Storage place'
    FocusControl = edtPlace
  end
  object lblNote: TLabel [3]
    Left = 10
    Top = 100
    Width = 70
    Height = 13
    Caption = 'Remarks'
  end
  object Label7: TLabel [4]
    Left = 10
    Top = 163
    Width = 50
    Height = 13
    Caption = 'Label7'
  end
  object lblFar: TLabel [5]
    Left = 10
    Top = 203
    Width = 50
    Height = 13
    Caption = 'Not for it'
  end
  object edtLot: TDBEdit [6]
    Left = 90
    Top = 10
    Width = 80
    Height = 21
    DataField = 'LOT'
    DataSource = dsParts
  end
  object edtHours: TDBEdit [7]
    Left = 140
    Top = 40
    Width = 80
    Height = 21
    DataField = 'HOURS'
    DataSource = dsParts
  end
  object edtMade: TDBEdit [8]
    Left = 246
    Top = 40
    Width = 80
    Height = 21
    DataField = 'MADE'
    DataSource = dsParts
  end
  object edtPlace: TDBEdit [9]
    Left = 10
    Top = 300
    Width = 80
    Height = 21
    DataField = 'PLACE'
    DataSource = dsParts
  end
  object edtNote: TDBEdit [10]
    Left = 10
    Top = 115
    Width = 200
    Height = 21
    DataField = 'NOTE'
    DataSource = dsParts
  end
  object edtGrade: TDBEdit [11]
    Left = 90
    Top = 160
    Width = 80
    Height = 21
    DataField = 'GRADE'
    DataSource = dsParts
  end
  object btnBetween: TButton [12]
    Left = 70
    Top = 200
    Width = 40
    Height = 21
    Caption = '...'
  end
  object edtShape: TDBEdit [13]
    Left = 120
    Top = 200
    Width = 80
    Height = 21
    DataField = 'SHAPE'
    DataSource = dsParts
  end
  object chkActive: TDBCheckBox [14]
    Left = 10
    Top = 240
    Width = 97
    Height = 17
    Caption = 'In use'
    DataField = 'ACTIVE'
    DataSource = dsLate
  end
  object edtWeight: TDBEdit [15]
    Left = 400
    Top = 300
    Width = 80
    Height = 21
    DataField = 'WEIGHT'
    DataSource = dsParts
  end
  object lcMain: TdxLayoutControl [16]
    Left = 500
    Top = 0
    Width = 300
    Height = 200
    object edtVendor: TcxDBTextEdit [0]
      Left = 90
      Top = 10
      DataBinding.DataField = 'VENDOR'
      DataBinding.DataSource = dsParts
    end
    object lcMainItem1: TdxLayoutItem
      CaptionOptions.Text = 'Supplied by'
      Control = edtVendor
    end
  end
  inherited tblParts: TTable
    inherited tblPartsHEAT: TIntegerField
      DisplayLabel = 'Heat number'
    end
  end
end
