unit System.Classes;

interface

uses
  System.SysUtils;

type
  ExceptClass = class of Exception;
  EFOpenError = class(Exception);

  TStream = class(TObject)
  public
    function Read(var pBuffer; pCount: NativeInt): NativeInt;
    function Write(const pBuffer; pCount: NativeInt): NativeInt;
  end;

  TFileStream = class(TStream)
  public
    constructor Create(const pPath: string);
  end;

implementation

function TStream.Read(var pBuffer; pCount: NativeInt): NativeInt;
begin
  Result:= pCount;
end;

function TStream.Write(const pBuffer; pCount: NativeInt): NativeInt;
begin
  Result:= pCount;
end;

constructor TFileStream.Create(const pPath: string);

  procedure RaiseError(pClass: ExceptClass);
  begin
    raise pClass.Create(pPath);
  end;

begin
  if pPath = '' then RaiseError(EFOpenError);
end;

end.
