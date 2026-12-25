unit System.SysUtils;

/// <summary>Stand-in for the platform library in the claim tests: own declarations, only what the marks need.</summary>

interface

type
  Exception = class(TObject)
  public
    constructor Create(const Msg: string);
  end;

  EConvertError = class(Exception)
  end;

  EArgumentException = class(Exception)
  end;

procedure Abort; noreturn;

implementation

constructor Exception.Create(const Msg: string);
begin
  inherited Create;
end;

procedure Abort;
begin
  raise Exception.Create('');
end;

end.