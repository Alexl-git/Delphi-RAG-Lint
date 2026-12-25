unit IgnoredMustUseResult;

interface

implementation

uses
  Winapi.Windows, System.SysUtils;

procedure Bad(const F: string; H: THandle);
var
  N: Integer;
begin
  DeleteFile(F);
  RenameFile(F, F + '.bak');
  ForceDirectories(F);
  ReleaseMutex(H);
  TryStrToInt(F, N);
  SetCurrentDir(F);
end;

procedure Good(const F: string; H: THandle);
var
  N: Integer;
begin
  if not DeleteFile(F) then
    Exit;
  if TryStrToInt(F, N) then
    Exit;
  Win32Check(CloseHandle(H));
  FileExists(F);
  Sleep(1);
end;

procedure DataBad(Qry: TFDQuery; Dict: TDictionary<string, Integer>; K: string; V: Integer);
begin
  TryStrToCurr(K, C);
  TryStrToUInt(K, U);
  TryEncodeDate(2026, 1, 1, D);
  Qry.Locate('ID', 5, []); Qry.Edit;
  Dict.TryGetValue(K, V);
end;

procedure DataGood(Qry: TFDQuery; Dict: TDictionary<string, Integer>; K: string; V: Integer; My: TMy);
var
  Ok: Boolean;
begin
  if Qry.Locate('ID', 5, []) then
    Exit;
  Ok := Dict.TryGetValue(K, V);
  My.Locate('x');
  Qry.Seek('x');
end;

procedure CursorBack(Qry: TFDQuery);
begin
  Qry.Locate('ID', 5, []);
end;

end.