object frmDfm: TfrmDfm
  Left = 0
  Top = 0
  Caption = 'Unused component fixture'
  ClientHeight = 300
  ClientWidth = 400
  OnCreate = FormCreate
  object Edit1: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object Button1: TButton
    Left = 8
    Top = 36
    Width = 75
    Height = 25
    Caption = 'Go'
    Action = actGo
    Images = ilIcons
    TabOrder = 1
  end
  object DBGrid1: TDBGrid
    Left = 8
    Top = 68
    Width = 320
    Height = 120
    DataSource = dsMain
    TabOrder = 2
  end
  object conMain: TFDConnection
    Left = 340
    Top = 8
  end
  object qryOld: TFDQuery
    Connection = conMain
    SQL.Strings = (
      'select 1 from rdb$database')
    Left = 340
    Top = 56
    object qryOldID: TIntegerField
      FieldName = 'ID'
    end
  end
  object qryUsed: TFDQuery
    Connection = conMain
    Left = 340
    Top = 104
  end
  object qryLinked: TFDQuery
    Connection = conMain
    Left = 340
    Top = 152
  end
  object dsMain: TDataSource
    DataSet = qryLinked
    Left = 340
    Top = 200
  end
  object tmrPoll: TTimer
    OnTimer = tmrPollTimer
    Left = 380
    Top = 8
  end
  object ilIcons: TImageList
    Left = 380
    Top = 56
  end
  object qryDyn: TFDQuery
    Connection = conMain
    Left = 380
    Top = 104
  end
  object tmrIdle: TTimer
    Enabled = False
    Left = 380
    Top = 152
  end
  object dsShared: TDataSource
    DataSet = dmData.qryShared
    Left = 380
    Top = 200
  end
  object cxGrid1: TcxGrid
    Left = 8
    Top = 196
    Width = 320
    Height = 96
    TabOrder = 3
    object cxGrid1DBTableView1: TcxGridDBTableView
      object cxGrid1DBTableView1Column1: TcxGridDBColumn
      end
    end
    object cxGrid1Level1: TcxGridLevel
      GridView = cxGrid1DBTableView1
    end
  end
  object alMain: TActionList
    Left = 420
    Top = 8
    object actGo: TAction
      Caption = 'Go'
    end
  end
  object alUnused: TActionList
    Left = 420
    Top = 56
    object actDead: TAction
      Caption = 'Dead'
    end
  end
end
