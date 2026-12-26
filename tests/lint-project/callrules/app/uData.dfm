object dmData: TdmData
  Height = 480
  Width = 640
  object conHitMain: TFDConnection
    Connected = True
    LoginPrompt = False
  end
  object conDesign: TFDConnection
    ConnectedStoredUsage = [auDesignTime]
    Connected = True
  end
  object conClosed: TFDConnection
    LoginPrompt = False
  end
  object qryHitOrders: TFDQuery
    Active = True
    Connection = conHitMain
    SQL.Strings = (
      'select * from ORDERS')
  end
  object qryHitOwnClass: TOrders
    Active = True
    Connection = conHitMain
  end
  object qryHitRunTime: TFDQuery
    ActiveStoredUsage = [auDesignTime, auRunTime]
    Active = True
    Connection = conHitMain
  end
  object qryClosed: TFDQuery
    Connection = conHitMain
  end
  object qryDesign: TFDQuery
    ActiveStoredUsage = [auDesignTime]
    Active = True
    Connection = conHitMain
  end
  object memRows: TFDMemTable
    Active = True
  end
  object memOwn: TBuffer
    Active = True
  end
  object cdsHitFetch: TClientDataSet
    Active = True
    ProviderName = 'dspOrders'
  end
  object cdsRows: TClientDataSet
    Active = True
  end
  object lnkPrinter: TPrinterLink
    Active = True
  end
  object lnkQuery: TQueryLight
    Active = True
  end
  object qryHitUnknown: TUnknownQuery
    Active = True
  end
  object lnkUnknown: TUnknownLink
    Active = True
  end
end
