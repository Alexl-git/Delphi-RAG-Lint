unit ThreadVarInit;

interface

uses
  System.SysUtils, System.Classes;

function CurrentLog: TStringList;
function CurrentCounter: Integer;
function LazyLog: TStringList;

threadvar
  GShared: Integer;

implementation

threadvar
  GLog: TStringList;
  GCounter: Integer;
  GLazy: TStringList;
  GUnused: Integer;

function CurrentLog: TStringList;
begin
  Result := GLog;
end;

function CurrentCounter: Integer;
begin
  Result := GCounter + GShared;
end;

function LazyLog: TStringList;
begin
  if GLazy = nil then
    GLazy := TStringList.Create;
  Result := GLazy;
end;

initialization
  GLog := TStringList.Create; // FIRE
  GCounter := 1; // FIRE
  GLazy := TStringList.Create;
  GUnused := 2;
  GShared := 3;

finalization
  GLog.Free;

end.
