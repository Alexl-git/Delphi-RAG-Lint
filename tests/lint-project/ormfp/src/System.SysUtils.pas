unit System.SysUtils;

{ The project lists units of the RTL, as ORM3 does: calls into them are resolved. }

interface

type
  Exception = class(TObject)
  public
    constructor Create(const pText: string);
  end;
  EOSError = class(Exception);
  EConvertError = class(Exception);
  TBytes = TArray<Byte>;

procedure RaiseLastOSError;

implementation

constructor Exception.Create(const pText: string);
begin
end;

procedure RaiseLastOSError;
var
  Error: EOSError;
begin
  Error:= EOSError.Create('last');
  raise Error;
end;

end.
