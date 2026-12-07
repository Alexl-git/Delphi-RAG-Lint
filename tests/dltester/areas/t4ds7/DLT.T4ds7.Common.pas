unit DLT.T4ds7.Common;

/// <summary>Shared helpers of the t4ds7 twins (DTEST4D slice 7, 1.69): small row-subset helpers over TTwinRows and fixture readers. Every engine call of these twins is a SPAWNED engine.</summary>
/// <remarks>Builds on DLT.T3s1.Common (TT3: spawned engine, hermetic copy, sql rows) and DLT.T2c4.Common (TC4Fx scratch folder, TC4Rec recorder). No dcc, no real DB.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.TwinKit;

type
  /// <summary>Static helpers shared by the t4ds7 twins.</summary>
  TT47 = class
  public
    /// <summary>Opens a scratch SQLite file through a sqlite3.dll and runs one or more statements (the engine's own `sql` verb is read-only).</summary>
    /// <param name="pDll">Full path of the sqlite3.dll beside the engine.</param>
    /// <param name="pDb">The scratch DB file (must exist).</param>
    /// <param name="pSql">The statements.</param>
    /// <returns>The sqlite result code (0 = ok); 1 when the DLL or an entry point is missing.</returns>
    class function SqliteExec(const pDll, pDb, pSql: string): Integer;
    /// <summary>Reads a fixture of this area (tests\dltester\areas\t4ds7\fixtures\&lt;pName&gt;) as ASCII text.</summary>
    /// <param name="pName">File name inside fixtures.</param>
    /// <returns>The text.</returns>
    class function Fix(const pName: string): string;
    /// <summary>Row numbers of a subset whose cells equal all the name/value pairs.</summary>
    /// <param name="pRows">The rows.</param>
    /// <param name="pSub">Row numbers of the subset.</param>
    /// <param name="pPairs">Alternating column name and wanted value.</param>
    /// <returns>The matching row numbers.</returns>
    class function Narrow(const pRows: TTwinRows; const pSub: TArray<Integer>; const pPairs: array of string): TArray<Integer>;
    /// <summary>Whether one row of a subset equals all the name/value pairs.</summary>
    /// <param name="pRows">The rows.</param>
    /// <param name="pSub">Row numbers of the subset (e.g. TTwinRows.OfRoutine).</param>
    /// <param name="pPairs">Alternating column name and wanted value.</param>
    /// <returns>True when a row of the subset matches.</returns>
    class function HasIn(const pRows: TTwinRows; const pSub: TArray<Integer>; const pPairs: array of string): Boolean;
    /// <summary>The cell values of a column over a subset, joined by a separator.</summary>
    /// <param name="pRows">The rows.</param>
    /// <param name="pSub">Row numbers of the subset.</param>
    /// <param name="pCol">Column name.</param>
    /// <param name="pSep">Separator.</param>
    /// <returns>The joined text.</returns>
    class function ColOf(const pRows: TTwinRows; const pSub: TArray<Integer>; const pCol, pSep: string): string;
    /// <summary>Scans fixture files line by line for a marker comment and records the 1-based line of each marker.</summary>
    /// <param name="pDir">Folder holding the files.</param>
    /// <param name="pFiles">File names inside pDir.</param>
    /// <param name="pRx">Regex whose group 1 is the marker name.</param>
    /// <param name="pLines">Receives marker name to line number (a repeated marker keeps the last line).</param>
    class procedure ScanMarkers(const pDir: string; const pFiles: array of string; const pRx: string; pLines: TDictionary<string, Integer>);
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

type
  TSqliteOpen = function(pFile: PAnsiChar; out pDb: Pointer; pFlags: Integer; pVfs: Pointer): Integer; cdecl;
  TSqliteExec = function(pDb: Pointer; pSql: PAnsiChar; pCb, pArg: Pointer; out pErr: Pointer): Integer; cdecl;
  TSqliteClose = function(pDb: Pointer): Integer; cdecl;

class function TT47.SqliteExec(const pDll, pDb, pSql: string): Integer;
const
  COpenReadWrite = 2;
begin
  Result:= 1;
  var Lib: HMODULE:= LoadLibrary(PChar(pDll));
  if Lib = 0 then
    Exit;
  try
    var FOpen: TSqliteOpen:= GetProcAddress(Lib, 'sqlite3_open_v2');
    var FExec: TSqliteExec:= GetProcAddress(Lib, 'sqlite3_exec');
    var FClose: TSqliteClose:= GetProcAddress(Lib, 'sqlite3_close');
    if not Assigned(FOpen) or not Assigned(FExec) or not Assigned(FClose) then
      Exit;
    var Db: Pointer;
    Result:= FOpen(PAnsiChar(UTF8String(pDb)), Db, COpenReadWrite, nil);
    if Result <> 0 then
      Exit;
    try
      var Err: Pointer;
      Result:= FExec(Db, PAnsiChar(UTF8String(pSql)), nil, nil, Err);
    finally
      FClose(Db);
    end;
  finally
    FreeLibrary(Lib);
  end;
end;

class function TT47.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4ds7\fixtures\' + pName), TEncoding.ASCII);
end;

class function TT47.Narrow(const pRows: TTwinRows; const pSub: TArray<Integer>; const pPairs: array of string): TArray<Integer>;
begin
  Result:= nil;
  for var R: Integer in pSub do
  begin
    var Ok: Boolean:= True;
    var K: Integer:= 0;
    while K < High(pPairs) do
    begin
      if not SameText(pRows.Cell(R, pPairs[K]), pPairs[K + 1]) then
        Ok:= False;
      Inc(K, 2);
    end;
    if Ok then
      Result:= Result + [R];
  end;
end;

class function TT47.HasIn(const pRows: TTwinRows; const pSub: TArray<Integer>; const pPairs: array of string): Boolean;
begin
  Result:= Length(Narrow(pRows, pSub, pPairs)) > 0;
end;

class function TT47.ColOf(const pRows: TTwinRows; const pSub: TArray<Integer>; const pCol, pSep: string): string;
begin
  Result:= '';
  for var R: Integer in pSub do
    Result:= Result + (if Result = '' then '' else pSep) + pRows.Cell(R, pCol);
end;

class procedure TT47.ScanMarkers(const pDir: string; const pFiles: array of string; const pRx: string; pLines: TDictionary<string, Integer>);
begin
  for var U: string in pFiles do
  begin
    var Src: TArray<string>:= TFile.ReadAllLines(pDir + '\' + U);
    for var I: Integer:= 0 to High(Src) do
    begin
      var M: TMatch:= TRegEx.Match(Src[I], pRx);
      if M.Success then
        pLines.AddOrSetValue(M.Groups[1].Value, I + 1);
    end;
  end;
end;

end.
