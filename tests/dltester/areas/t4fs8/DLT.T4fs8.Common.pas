unit DLT.T4fs8.Common;

/// <summary>Shared helpers of the t4fs8 twins (DTEST4F slice 8, 1.68/1.69): a check recorder that refuses an unregistered id and counts
/// the runner's own final verdict line as one more check, and a tiny SQLite writer / reader over the engine's own sqlite3.dll
/// (the twin of the runners' DlSqlite.ps1).</summary>
/// <remarks>The SQLite helper loads the sqlite3.dll that sits beside the engine exe under test and only ever opens the files it is given:
/// every caller passes a scratch DB. No real index DB is opened by this unit. Category t4fs8.</remarks>

interface

uses
  System.SysUtils,
  DLT.T2c4.Common;

type
  /// <summary>Check recorder of one twin fixture: TC4Rec plus a registered-id guard and the runner verdict line.</summary>
  /// <remarks>Add raises for an id that TC4Registry does not list for the test method, so a typo cannot silently drop a check.</remarks>
  TS8Rec = class
  strict private
    FRec: TC4Rec;
    FIds: TArray<string>;
    FFailed: Boolean;
  public
    /// <summary>Creates the recorder for one registered test method.</summary>
    /// <param name="pMethod">The test method name given to TC4Registry.Add.</param>
    constructor Create(const pMethod: string);
    /// <summary>Frees the recorder.</summary>
    destructor Destroy; override;
    /// <summary>Records one check (the runner's Check).</summary>
    /// <param name="pId">The check label; must be registered.</param>
    /// <param name="pOk">The verdict.</param>
    /// <param name="pDetail">Failure detail.</param>
    /// <exception cref="EArgumentException">The id is not registered.</exception>
    procedure Add(const pId: string; pOk: Boolean; const pDetail: string = '');  // dl:ok default-parameter@974c -- REVIEWED 2026-12-09 DTEST4F: a test-harness recorder: pDetail mirrors TC4Rec.Add, every caller is rebuilt with the area
    /// <summary>Records the runner's final PASS / FAIL line as one more check: green only when every earlier check was.</summary>
    /// <param name="pRunner">The label of the verdict line (the runner name).</param>
    procedure Finish(const pRunner: string);
    /// <summary>Asserts one recorded check (the body of the provider test).</summary>
    /// <param name="pId">The check label.</param>
    procedure AssertCheck(const pId: string);
  end;

  /// <summary>Minimal SQLite access over the engine's sqlite3.dll (DlSqlite.ps1 twin).</summary>
  TS8Sql = class
  public
    /// <summary>Runs one or more statements read-write.</summary>
    /// <param name="pDb">The scratch database file.</param>
    /// <param name="pSql">The statement text.</param>
    /// <returns>The sqlite result code (0 = ok).</returns>
    class function Exec(const pDb, pSql: string): Integer;
    /// <summary>First column of the first row as text.</summary>
    /// <param name="pDb">The scratch database file (opened read-only).</param>
    /// <param name="pSql">A SELECT.</param>
    /// <returns>The trimmed text, or empty for no row / NULL.</returns>
    class function Scalar(const pDb, pSql: string): string;
  end;

  /// <summary>The scratch index of the worktree's own src\cli units that the "real DB" runners (src\cli\_D-RAG\drag-lint.sqlite) are redesigned onto.</summary>
  /// <remarks>Built once per test process by a spawned `index <src\cli> --db <scratch>` (about 90 s) and then shared read-only: a twin that must change a DB
  /// takes its own Copy. The real src\cli\_D-RAG database is never opened. The scratch folder is dropped when the process ends.</remarks>
  TS8Cli = class
  public
    /// <summary>The folder the scratch index covers (the worktree's src\cli).</summary>
    /// <returns>The absolute folder.</returns>
    class function SrcDir: string;
    /// <summary>The shared scratch index (read-only for callers).</summary>
    /// <returns>The DB path; built on first use.</returns>
    /// <exception cref="EInOutError">The scratch index did not build.</exception>
    class function Db: string;
    /// <summary>A private copy of the shared index.</summary>
    /// <param name="pDestDir">The folder to copy into.</param>
    /// <returns>The copy's path.</returns>
    class function Copy(const pDestDir: string): string;
  end;

/// <summary>The MD5 of a file as hex text (Get-FileHash -Algorithm MD5).</summary>
/// <param name="pPath">The file.</param>
/// <returns>Upper-case hex.</returns>
function S8Md5(const pPath: string): string;

/// <summary>Whether a regular expression matches (PowerShell -match, case-insensitive).</summary>
/// <param name="pText">The text.</param>
/// <param name="pPattern">The pattern.</param>
/// <returns>True on a match.</returns>
function S8Match(const pText, pPattern: string): Boolean;

/// <summary>Whether a regular expression matches with ^ and $ anchoring at every line (PowerShell -match with (?m)).</summary>
/// <param name="pText">The text.</param>
/// <param name="pPattern">The pattern.</param>
/// <returns>True on a match.</returns>
function S8MatchMulti(const pText, pPattern: string): Boolean;

/// <summary>The last non-empty line of a text.</summary>
/// <param name="pText">The text.</param>
/// <returns>The line, trimmed.</returns>
function S8LastLine(const pText: string): string;

/// <summary>The first line of a text matching a pattern.</summary>
/// <param name="pText">The text.</param>
/// <param name="pPattern">The pattern.</param>
/// <returns>The line, trimmed; empty when none.</returns>
function S8FirstLineMatching(const pText, pPattern: string): string;

/// <summary>Writes ASCII text with CRLF line ends (the runners' WriteAscii).</summary>
/// <param name="pPath">The file.</param>
/// <param name="pText">The text; LF or CRLF.</param>
procedure S8WriteAscii(const pPath, pText: string);

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  CLI_INDEX_TIMEOUT_MS = 1_200_000;  { 20 min: the src\cli index takes about 90 s on a quiet machine }
  SQLITE_OPEN_READONLY = 1;
  SQLITE_OPEN_READWRITE = 2;
  SQLITE_ROW = 100;
  SQLITE_NO_STRLEN = -1;

type
  TOpenV2 = function(pFile: PAnsiChar; out pDb: Pointer; pFlags: Integer; pVfs: Pointer): Integer; cdecl;
  TClose = function(pDb: Pointer): Integer; cdecl;
  TExec = function(pDb: Pointer; pSql: PAnsiChar; pCb, pArg, pErr: Pointer): Integer; cdecl;
  TPrepare = function(pDb: Pointer; pSql: PAnsiChar; pLen: Integer; out pStmt: Pointer; pTail: Pointer): Integer; cdecl;
  TStep = function(pStmt: Pointer): Integer; cdecl;
  TFinalize = function(pStmt: Pointer): Integer; cdecl;
  TColText = function(pStmt: Pointer; pCol: Integer): PAnsiChar; cdecl;

var
  GModule: THandle;
  GOpen: TOpenV2;
  GClose: TClose;
  GExec: TExec;
  GPrepare: TPrepare;
  GStep: TStep;
  GFinalize: TFinalize;
  GColText: TColText;
  GCliDb: string;
  GCliDir: string;

procedure LoadSqlite;
begin
  if GModule <> 0 then Exit;
  var Dll: string:= TPath.Combine(ExtractFileDir(TT3.Exe), 'sqlite3.dll');
  GModule:= LoadLibrary(PChar(Dll));
  if GModule = 0 then raise EFileNotFoundException.Create('cannot load ' + Dll);
  GOpen:= GetProcAddress(GModule, 'sqlite3_open_v2');
  GClose:= GetProcAddress(GModule, 'sqlite3_close');
  GExec:= GetProcAddress(GModule, 'sqlite3_exec');
  GPrepare:= GetProcAddress(GModule, 'sqlite3_prepare_v2');
  GStep:= GetProcAddress(GModule, 'sqlite3_step');
  GFinalize:= GetProcAddress(GModule, 'sqlite3_finalize');
  GColText:= GetProcAddress(GModule, 'sqlite3_column_text');
end;

function OpenDb(const pDb: string; pFlags: Integer): Pointer;
begin
  LoadSqlite;
  var Db: Pointer:= nil;
  var Rc: Integer:= GOpen(PAnsiChar(UTF8String(pDb)), Db, pFlags, nil);
  if Rc <> 0 then
  begin
    if Db <> nil then GClose(Db);
    raise EInOutError.Create('sqlite open rc=' + IntToStr(Rc) + ' ' + pDb);
  end;
  Result:= Db;
end;

{ TS8Rec }

constructor TS8Rec.Create(const pMethod: string);
begin
  inherited Create;
  FRec:= TC4Rec.Create;
  FIds:= TC4Registry.Ids(pMethod);
end;

destructor TS8Rec.Destroy;
begin
  FRec.Free;
  inherited Destroy;
end;

procedure TS8Rec.Add(const pId: string; pOk: Boolean; const pDetail: string);  // dl:ok boolean-flag-parameter@b007 -- REVIEWED 2026-12-09 DTEST4F: pOk is the verdict being recorded (the runner's Check name, ok, detail), not a behaviour switch
begin
  var Known: Boolean:= False;
  for var S: string in FIds do
    if S = pId then Known:= True;
  if not Known then raise EArgumentException.Create('TS8Rec: check id is not registered: ' + pId);
  if not pOk then FFailed:= True;
  FRec.Add(pId, pOk, pDetail);
end;

procedure TS8Rec.Finish(const pRunner: string);
begin
  Add(pRunner, not FFailed, 'a check above failed');
end;

procedure TS8Rec.AssertCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

{ TS8Sql }

class function TS8Sql.Exec(const pDb, pSql: string): Integer;
begin
  var Db: Pointer:= OpenDb(pDb, SQLITE_OPEN_READWRITE);
  try
    Result:= GExec(Db, PAnsiChar(UTF8String(pSql)), nil, nil, nil);
  finally
    GClose(Db);
  end;
end;

class function TS8Sql.Scalar(const pDb, pSql: string): string;
begin
  Result:= '';
  var Db: Pointer:= OpenDb(pDb, SQLITE_OPEN_READONLY);
  try
    var St: Pointer:= nil;
    if GPrepare(Db, PAnsiChar(UTF8String(pSql)), SQLITE_NO_STRLEN, St, nil) <> 0 then
      raise EInOutError.Create('sqlite prepare failed: ' + pSql);
    try
      if GStep(St) = SQLITE_ROW then
      begin
        var P: PAnsiChar:= GColText(St, 0);
        if P <> nil then Result:= string(UTF8String(P)).Trim;
      end;
    finally
      GFinalize(St);
    end;
  finally
    GClose(Db);
  end;
end;

{ TS8Cli }

class function TS8Cli.SrcDir: string;
begin
  Result:= TDLPaths.Repo('src\cli');
end;

class function TS8Cli.Db: string;
begin
  if GCliDb = '' then
  begin
    GCliDir:= TDLWorkDir.New('t4fs8-cliidx');
    var Target: string:= TT4fDb.Guard(TPath.Combine(GCliDir, 'cli.sqlite'));
    var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', SrcDir, '--db', Target, '--quiet'], GCliDir, CLI_INDEX_TIMEOUT_MS);
    if (R.ExitCode <> 0) or not TFile.Exists(Target) then
      raise EInOutError.Create('t4fs8: the scratch index of src\cli did not build: ' + R.Both);
    GCliDb:= Target;
  end;
  Result:= GCliDb;
end;

class function TS8Cli.Copy(const pDestDir: string): string;
begin
  TDirectory.CreateDirectory(pDestDir);
  Result:= TT4fDb.Guard(TPath.Combine(pDestDir, 'cli-copy.sqlite'));
  TFile.Copy(Db, Result, True);
end;

function S8Md5(const pPath: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pPath).ToUpper;
end;

function S8Match(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function S8MatchMulti(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase, roMultiLine]);
end;

function S8LastLine(const pText: string): string;
begin
  Result:= '';
  for var L: string in pText.Split([#10]) do
    if L.Trim <> '' then Result:= L.Trim;
end;

function S8FirstLineMatching(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in pText.Split([#10]) do
    if S8Match(L, pPattern) then Exit(L.Trim);
end;

procedure S8WriteAscii(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  TFile.WriteAllText(pPath, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

initialization
finalization
  if GCliDir <> '' then TDLWorkDir.Drop(GCliDir);

end.
