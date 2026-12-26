unit LibText;

{ Stands for a library: only the library index of the test holds it. }

interface

type
  TLibBase = class
  public
    function Squeeze(const pText: string): string;
  end;

  TLibWorker = class
  public
    function Name: string; virtual;
  end;

function Squeeze(const pText: string): string;
function CountOf(const pText: string; pChar: Char): Integer;
function Twice(pValue: Integer): Integer;
function Counted(const pText: string): string;
function NeedText(const pText: string): string;
function NeedDeep(const pText: string): string;
function Take(var pText: string): string;
function Same(const pText: string): string; overload;
function Same(pValue: Integer): Integer; overload;
function NameOf(pWorker: TLibWorker): string;
function Peek(pData: Pointer): Integer;
function Outside(pValue: Integer): Integer; stdcall;
function Built(pValue: Integer): Integer;
procedure Shout(const pText: string);

var
  Calls: Integer;

implementation

uses
  System.SysUtils;

function TLibBase.Squeeze(const pText: string): string;
begin
  Inc(Calls);
  Result := pText;
end;

function TLibWorker.Name: string;
begin
  Result := '';
end;

function Squeeze(const pText: string): string;
begin
  Result := '';
  for var I := 1 to Length(pText) do
    if pText[I] <> ' ' then
      Result := Result + pText[I]; { a raise in a comment is no exception }
end;

function CountOf(const pText: string; pChar: Char): Integer;
begin
  Result := 0;
  for var I := 1 to Length(pText) do
    if pText[I] = pChar then
      Inc(Result);
end;

function Twice(pValue: Integer): Integer;
begin
  Result := 2 * pValue;
end;

function Counted(const pText: string): string;
begin
  Inc(Calls);
  Result := pText;
end;

function NeedText(const pText: string): string;
begin
  if pText = '' then
    raise Exception.Create('no text');
  Result := pText;
end;

function NeedDeep(const pText: string): string;
begin
  Result := NeedText(pText);
end;

function Take(var pText: string): string;
begin
  Result := pText;
  pText := '';
end;

function Same(const pText: string): string;
begin
  Result := pText;
end;

function Same(pValue: Integer): Integer;
begin
  Calls := pValue;
  Result := pValue;
end;

function NameOf(pWorker: TLibWorker): string;
begin
  Result := pWorker.Name;
end;

function Peek(pData: Pointer): Integer;
begin
  Result := PInteger(pData)^;
end;

function Outside(pValue: Integer): Integer; stdcall; external 'outside.dll';

function Built(pValue: Integer): Integer;
begin
  {$IFDEF LIB_COUNTS}
  Inc(Calls);
  {$ENDIF}
  Result := 2 * pValue;
end;

procedure Shout(const pText: string);
begin
  Writeln(pText);
end;

end.
