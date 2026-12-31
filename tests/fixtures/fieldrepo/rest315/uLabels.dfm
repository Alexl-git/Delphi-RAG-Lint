object frmLabels: TfrmLabels
  Left = 0
  Top = 0
  Caption = 'Labels'
  object Label1: TLabel
    Left = 8
    Top = 11
    Width = 60
    Height = 13
    Caption = 'Outline form'
    FocusControl = edtShape
  end
  object edtShape: TDBEdit
    Left = 90
    Top = 8
    Width = 121
    Height = 21
    DataField = 'SHAPE'
    DataSource = dsL
  end
  object Label2: TLabel
    Left = 8
    Top = 41
    Width = 60
    Height = 13
    Caption = 'Contour'
    FocusControl = edtShape2
  end
  object edtShape2: TDBEdit
    Left = 90
    Top = 38
    Width = 121
    Height = 21
    DataField = 'SHAPE'
    DataSource = dsL
  end
  object qryL: TFDQuery
    SQL.Strings = (
      'SELECT * FROM PARTS')
  end
  object dsL: TDataSource
    DataSet = qryL
  end
end
