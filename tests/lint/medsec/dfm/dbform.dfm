object dmDb: TdmDb
  object FireEncrypt: TFDConnection
    Params.Strings = (
      'DriverID=MSSQL'
      'Server=db01'
      'Encrypt=No')
    LoginPrompt = False
  end
  object FireTrust: TFDConnection
    Params.Strings = (
      'DriverID=MSSQL'
      'Server=db01'
      'ODBCAdvanced=TrustServerCertificate=yes')
  end
  object FireAdo: TADOConnection
    ConnectionString =
      'Provider=MSOLEDBSQL;Data Source=db01;Initial Catalog=Sales;Encr' +
      'ypt=False'
  end
  object QuietSecure: TFDConnection
    Params.Strings = (
      'DriverID=MSSQL'
      'Server=db01'
      'Encrypt=Yes')
  end
  object QuietLocal: TFDConnection
    Params.Strings = (
      'DriverID=MSSQL'
      'Server=localhost'
      'Encrypt=No')
  end
  object QuietSqlite: TFDConnection
    Params.Strings = (
      'DriverID=SQLite'
      'Database=C:\Data\local.sdb'
      'Encrypt=No')
  end
  object QuietAdo: TADOConnection
    ConnectionString = 'Provider=MSOLEDBSQL;Data Source=db01;Encrypt=True'
  end
end
