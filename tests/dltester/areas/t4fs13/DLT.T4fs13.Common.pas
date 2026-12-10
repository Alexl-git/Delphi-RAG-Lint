unit DLT.T4fs13.Common;

/// <summary>Shared helpers of the t4fs13 twins (DTEST4F slice 13, 1.68/1.69, under the parity gate): a private engine COPY with a manifest of its own beside it, ASCII/CRLF fixture writing, a regex test and a thin raw sqlite3.dll reader/writer for the runners that read (or poison) a scratch DB through DlSqlite.</summary>
/// <remarks>Never touches a real DB: every sqlite path goes through TT4fDb.Guard. The sqlite3.dll used is the private engine's own, loaded by full path. Category t4fs13.</remarks>

interface

uses
  System.SysUtils,
  System.RegularExpressions;

type
  /// <summary>Static helpers of the t4fs13 twins.</summary>
  TT4s13 = class
  public
    /// <summary>Copies the private engine (drag-lint.exe, every .dll and .castlib beside it, the rules folder) into pDir; it never copies a drag-lint.json.</summary>
    /// <param name="pDir">Target folder (created when missing).</param>
    /// <returns>Absolute path of the copy's drag-lint.exe.</returns>
    /// <exception cref="EFileNotFoundException">No engine exe (DLTESTER_ENGINE_EXE unset).</exception>
    class function EngineCopy(const pDir: string): string;
    /// <summary>Writes pText beside an engine copy as its drag-lint.json (ASCII, CRLF).</summary>
    /// <param name="pDir">The engine copy folder.</param>
    /// <param name="pText">The manifest text.</param>
    class procedure WriteManifest(const pDir, pText: string);
    /// <summary>The runners' Write-Ascii: pText with every line break normalised to CRLF, written 7-bit ASCII without a BOM.</summary>
    /// <param name="pPath">Target file; its folder is created when missing.</param>
    /// <param name="pText">The text.</param>
    class procedure WriteAscii(const pPath, pText: string);
    /// <summary>True when pText matches pPattern (case-sensitive unless the pattern carries (?i)); PowerShell -match / -cmatch.</summary>
    /// <param name="pText">Text to search.</param>
    /// <param name="pPattern">Regular expression.</param>
    /// <returns>True on a match.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>PowerShell -match: case-insensitive regular expression test.</summary>
    /// <param name="pText">Text to search.</param>
    /// <param name="pPattern">Regular expression.</param>
    /// <returns>True on a match.</returns>
    class function RxI(const pText, pPattern: string): Boolean;
    /// <summary>First line of pText, trimmed (empty when pText is empty).</summary>
    /// <param name="pText">Text.</param>
    /// <returns>The first line.</returns>
    class function FirstLine(const pText: string): string;
  end;

  /// <summary>Raw sqlite3.dll access to a SCRATCH database (the runners' DlSqlite): rows as text, NULL as the empty string.</summary>
  TT4s13Sqlite = class
  public
    /// <summary>Runs one SELECT and returns every row.</summary>
    /// <param name="pDb">Scratch database path (never a real index; TT4fDb.Guard refuses those).</param>
    /// <param name="pSql">The statement.</param>
    /// <returns>Rows of column texts; a NULL column is the empty string.</returns>
    /// <exception cref="EInOutError">The database cannot be opened or the statement fails.</exception>
    class function Query(const pDb, pSql: string): TArray<TArray<string>>;
    /// <summary>Runs one non-query statement (the runners' DlSqlite Exec) on a scratch DB.</summary>
    /// <param name="pDb">Scratch database path.</param>
    /// <param name="pSql">The statement.</param>
    /// <exception cref="EInOutError">The database cannot be opened or the statement fails.</exception>
    class procedure Exec(const pDb, pSql: string);
  end;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4f.Common;

type
  TSqliteOpen = function(pFile: PAnsiChar; out pDb: Pointer; pFlags: Integer; pVfs: PAnsiChar): Integer; cdecl;
  TSqlitePrepare = function(pDb: Pointer; pSql: PAnsiChar; pLen: Integer; out pStmt: Pointer; pTail: Pointer): Integer; cdecl;
  TSqliteStep = function(pStmt: Pointer): Integer; cdecl;
  TSqliteColCount = function(pStmt: Pointer): Integer; cdecl;
  TSqliteColText = function(pStmt: Pointer; pCol: Integer): PAnsiChar; cdecl;
  TSqliteFinalize = function(pStmt: Pointer): Integer; cdecl;
  TSqliteClose = function(pDb: Pointer): Integer; cdecl;
  TSqliteExec = function(pDb: Pointer; pSql: PAnsiChar; pCb: Pointer; pArg: Pointer; pErr: Pointer): Integer; cdecl;
  TSqliteErrmsg = function(pDb: Pointer): PAnsiChar; cdecl;

const
  SqliteOk = 0;
  SqliteRow = 100;
  SqliteOpenReadOnly = 1;
  SqliteOpenReadWrite = 2;

var
  GLib: HMODULE = 0;
  GOpen: TSqliteOpen;
  GPrepare: TSqlitePrepare;
  GStep: TSqliteStep;
  GColCount: TSqliteColCount;
  GColText: TSqliteColText;
  GFinalize: TSqliteFinalize;
  GClose: TSqliteClose;
  GExec: TSqliteExec;
  GErrmsg: TSqliteErrmsg;

procedure LoadSqlite;
begin
  if GLib <> 0 then Exit;
  var Dll: string:= TPath.Combine(ExtractFilePath(TDLPaths.EngineExe), 'sqlite3.dll');
  GLib:= LoadLibrary(PChar(Dll));
  if GLib = 0 then raise EInOutError.Create('t4fs13: cannot load ' + Dll);
  GOpen:= GetProcAddress(GLib, 'sqlite3_open_v2');
  GPrepare:= GetProcAddress(GLib, 'sqlite3_prepare_v2');
  GStep:= GetProcAddress(GLib, 'sqlite3_step');
  GColCount:= GetProcAddress(GLib, 'sqlite3_column_count');
  GColText:= GetProcAddress(GLib, 'sqlite3_column_text');
  GFinalize:= GetProcAddress(GLib, 'sqlite3_finalize');
  GClose:= GetProcAddress(GLib, 'sqlite3_close');
  GExec:= GetProcAddress(GLib, 'sqlite3_exec');
  GErrmsg:= GetProcAddress(GLib, 'sqlite3_errmsg');
end;

function OpenDb(const pDb: string; pFlags: Integer): Pointer;
begin
  LoadSqlite;
  var Utf: UTF8String:= UTF8String(TT4fDb.Guard(pDb));
  var Db: Pointer:= nil;
  var Rc: Integer:= GOpen(PAnsiChar(Utf), Db, pFlags, nil);
  if Rc <> SqliteOk then
  begin
    if Db <> nil then GClose(Db);
    raise EInOutError.CreateFmt('t4fs13: sqlite3_open_v2(%s) failed: %d', [pDb, Rc]);
  end;
  Result:= Db;
end;

{ TT4s13 }

class function TT4s13.EngineCopy(const pDir: string): string;
begin
  var Src: string:= TDLPaths.EngineExe;
  if Src = '' then
    raise EFileNotFoundException.Create('no engine exe: set DLTESTER_ENGINE_EXE');
  var Dir: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(Src));
  TDirectory.CreateDirectory(pDir);
  for var F: string in TDirectory.GetFiles(Dir) do
  begin
    var N: string:= ExtractFileName(F);
    if SameText(N, 'drag-lint.exe') or SameText(ExtractFileExt(N), '.dll') or SameText(ExtractFileExt(N), '.castlib') then
      TFile.Copy(F, TPath.Combine(pDir, N), True);
  end;
  var RulesSrc: string:= TPath.Combine(Dir, 'rules');
  if TDirectory.Exists(RulesSrc) then
    for var F: string in TDirectory.GetFiles(RulesSrc, '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(TPath.Combine(pDir, 'rules'), F.Substring(RulesSrc.Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
  Result:= TPath.Combine(pDir, 'drag-lint.exe');
end;

class procedure TT4s13.WriteManifest(const pDir, pText: string);
begin
  WriteAscii(TPath.Combine(pDir, 'drag-lint.json'), pText);
end;

class procedure TT4s13.WriteAscii(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  TFile.WriteAllText(pPath, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

class function TT4s13.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class function TT4s13.RxI(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4s13.FirstLine(const pText: string): string;
begin
  var L: TArray<string>:= pText.Split([#10]);
  Result:= if Length(L) > 0 then L[0].Trim else '';
end;

{ TT4s13Sqlite }

class function TT4s13Sqlite.Query(const pDb, pSql: string): TArray<TArray<string>>;
begin
  Result:= nil;
  var Db: Pointer:= OpenDb(pDb, SqliteOpenReadOnly);
  try
    var Utf: UTF8String:= UTF8String(pSql);
    var Stmt: Pointer:= nil;
    if GPrepare(Db, PAnsiChar(Utf), -1, Stmt, nil) <> SqliteOk then
      raise EInOutError.Create('t4fs13: sqlite prepare failed: ' + string(UTF8String(GErrmsg(Db))));
    try
      var N: Integer:= GColCount(Stmt);
      while GStep(Stmt) = SqliteRow do
      begin
        var Row: TArray<string>:= nil;
        SetLength(Row, N);
        for var C: Integer:= 0 to N - 1 do
        begin
          var P: PAnsiChar:= GColText(Stmt, C);
          Row[C]:= if P = nil then '' else string(UTF8String(P));
        end;
        Result:= Result + [Row];
      end;
    finally
      GFinalize(Stmt);
    end;
  finally
    GClose(Db);
  end;
end;

class procedure TT4s13Sqlite.Exec(const pDb, pSql: string);
begin
  var Db: Pointer:= OpenDb(pDb, SqliteOpenReadWrite);
  try
    var Utf: UTF8String:= UTF8String(pSql);
    if GExec(Db, PAnsiChar(Utf), nil, nil, nil) <> SqliteOk then
      raise EInOutError.Create('t4fs13: sqlite exec failed: ' + string(UTF8String(GErrmsg(Db))));
  finally
    GClose(Db);
  end;
end;

end.
