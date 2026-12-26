unit System.SysUtils;

interface

type
  Exception = class(TObject)
  end;

  EOSError = class(Exception)
  public
    ErrorCode: Cardinal;
  end;

implementation

end.
