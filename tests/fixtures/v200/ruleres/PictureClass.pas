unit PictureClass;

{ The picture class FieldOwnedKinds.pas uses, and a reader with var parameters. }

interface

type
  TPicture = class
  public
    Size: Integer;
    procedure Load;
  end;

  TReader = class
  public
    function Read(var AValue: Integer): Boolean; overload;
    function Read(var APicture: TPicture): Boolean; overload;
    function ReadInPlace(var APicture: TPicture): Boolean;
    function ReadFreed(var APicture: TPicture): Boolean;
    function ReadMaybe(var APicture: TPicture): Boolean;
  end;

implementation

uses
  System.SysUtils;

procedure TPicture.Load;
begin
  Inc(Size);
end;

function TReader.Read(var AValue: Integer): Boolean;
begin
  AValue := 1;
  Result := True;
end;

function TReader.Read(var APicture: TPicture): Boolean;
begin
  Result := False;
  try
    APicture := TPicture.Create;
    APicture.Load;
    Result := True;
  finally
    Writeln('read');
  end;
end;

function TReader.ReadInPlace(var APicture: TPicture): Boolean;
begin
  APicture.Load;
  Result := True;
end;

function TReader.ReadFreed(var APicture: TPicture): Boolean;
begin
  FreeAndNil(APicture);
  APicture := TPicture.Create;
  Result := True;
end;

function TReader.ReadMaybe(var APicture: TPicture): Boolean;
begin
  if APicture = nil then
    APicture := TPicture.Create;
  Result := True;
end;

end.
