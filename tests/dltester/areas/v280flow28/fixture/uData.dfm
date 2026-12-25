object dmData: TdmData
  OnCreate = DataModuleCreate
  Left = 200
  Top = 108
  Height = 200
  Width = 300
  object qryOrders: TQuery
    AfterOpen = qryOrdersAfterOpen
    AfterPost = qryOrdersAfterPost
    AfterScroll = qryOrdersAfterScroll
    BeforeOpen = qryOrdersBeforeOpen
    BeforePost = qryOrdersBeforePost
    OnNewRecord = qryOrdersNewRecord
    Left = 16
    Top = 16
  end
  object qryPlain: TQuery
    Left = 48
    Top = 16
  end
  object qryCode: TQuery
    Left = 80
    Top = 16
  end
  object dsOrders: TDataSource
    DataSet = qryOrders
    OnDataChange = dsOrdersDataChange
    Left = 16
    Top = 48
  end
end
