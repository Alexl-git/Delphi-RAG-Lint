object frmTags: TfrmTags
  Left = 0
  Top = 0
  Caption = 'Tags'
  ClientHeight = 120
  ClientWidth = 360
  OnCreate = FormCreate
  TextHeight = 13
  object edtTag: TDBEdit
    Left = 80
    Top = 16
    Width = 250
    Height = 21
    DataField = 'TAG'
    DataSource = dsTags
    TabOrder = 0
  end
  object cnnTags: TFDConnection
    Left = 24
    Top = 64
  end
  object qryTags: TFDQuery
    AfterPost = qryTagsAfterPost
    CachedUpdates = True
    Connection = cnnTags
    SQL.Strings = (
      'SELECT ID, TAG FROM TAGS')
    Left = 88
    Top = 64
  end
  object qryLog: TFDQuery
    Connection = cnnTags
    SQL.Strings = (
      'INSERT INTO TAGLOG (ID) VALUES (1)')
    Left = 152
    Top = 64
  end
  object dsTags: TDataSource
    DataSet = qryTags
    Left = 216
    Top = 64
  end
end
