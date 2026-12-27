unit DLT.T4fs4.LspReaderGuard;

/// <summary>Twin of run_lsp_reader_guard.ps1 (PLAN-multi-client-index-safety, ruling 2): the LSP server is a READER of every --db it is handed.
/// V1-V4 fixture index (WAL, populated); C1 a WAL project DB survives a full editor session byte-identical, no -wal, still answering; C2 a
/// rollback-journal DB is not converted to WAL (header byte 18 stays 1); C3 a stale v12 DB named FIRST is refused on stderr, byte-identical,
/// and the current DB behind it is still served; PC `index` on a v12 file DOES move its md5 (the byte-identity sentinel can see a migrate); S
/// static: every `.Migrate` in DRagLint.LSP.Server.pas belongs to BuildEphemeralStore, scanned over the CODE projection with planted negatives
/// (S0a/S0b) and the raw-line control (S0c).</summary>
/// <remarks>30 tests, 1:1 with the runner's Check lines. The runner's DlSqlite.ps1 P/Invoke (the "python" blocker) is TT4fSqlite (the staged
/// sqlite3.dll, scratch DBs only); the lexer `ConvertTo-PascalProjections` of lib\CliFlagVerbMap.ps1 is ported here as ProjectCode (comments and
/// string literals blanked, length and newlines preserved). The static half reads the WORKTREE's src\lsp\DRagLint.LSP.Server.pas. Four
/// scripted `lsp` sessions WITHOUT the platform library (DRAGLINT_CONTEXT_DEFAULTS points at a missing scratch file). Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_reader_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspReaderGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspReaderGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.Hash,
  System.Classes,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_V1 = 'V1 fixture index exits 0';
  ID_V2 = 'V2 fixture has NO pending -wal';
  ID_V3 = 'V3 fixture is WAL (header byte 18 = 2)';
  ID_V4 = 'V4 fixture is POPULATED (files rows > 0), not merely present';
  ID_C1A = 'C1 hover answers from the project DB (a reader still reads)';
  ID_C1B = 'C1 file byte-identical after the session';
  ID_C1C = 'C1 no -wal left behind';
  ID_C1D = 'C1 header still WAL';
  ID_C1E = 'C1 stderr reports no open failure';
  ID_C2A = 'C2 precondition: header byte 18 = 1 (rollback journal)';
  ID_C2B = 'C2 hover still answers';
  ID_C2C = 'C2 header STILL 1 -- the reader did not rewrite the journal mode';
  ID_C2D = 'C2 file byte-identical';
  ID_C3A = 'C3 precondition: v12 fixture created, POPULATED (one files row)';
  ID_C3B = 'C3 stderr REFUSES the stale DB by name';
  ID_C3C = 'C3 stderr says a reader does not migrate';
  ID_C3D = 'C3 the stale DB is byte-identical (NOT migrated by the editor)';
  ID_C3E = 'C3 the stale DB still says schema 12';
  ID_C3F = 'C3 the CURRENT DB behind it is still served (hover answers)';
  ID_C3G = 'C3 the current DB is byte-identical too';
  ID_PC1 = 'PC index on the v12 file exits 0 (it migrates, as a writer should)';
  ID_PC2 = 'PC md5 CHANGED -- so byte-identity above is a real assertion';
  ID_S0 = 'S0 POSITIVE CONTROL: the scan attributes a .Migrate planted in the constructor';
  ID_S0A = 'S0a PLANT: a .Migrate inside /// doc-comment, { } (multi-line), (* *), // and a string literal is NOT a site';
  ID_S0B = 'S0b PLANT: a routine header quoted inside a { } comment does not move the attribution';
  ID_S0C = 'S0c CONTROL: under the OLD raw-line scan the same plant moves the attribution to the quoted header (S0b is capable of failing)';
  ID_S1 = 'S1 the scan found .Migrate sites at all (the ephemeral store still migrates its own %TEMP% db)';
  ID_S2 = 'S2 no .Migrate outside BuildEphemeralStore (the --db loop does not migrate)';
  ID_S3 = 'S3 found the --db constructor';
  ID_S4 = 'S4 the --db constructor opens each store READ-ONLY (OpenReaderStore(Path) -> Create(APath, ...True))';
  EPHEMERAL = 'TLSPServer.BuildEphemeralStore';
  HOVER_RX = 'ProjUnit\.TProjectThing\.ProjectOwnMethod';
  HEADER_BYTE = 18;
  PLANT_LINE = 13;
  PROJ_SRC = '''
    unit ProjUnit;

    interface

    type
      TProjectThing = class
      public
        procedure ProjectOwnMethod(ACount: Integer);
      end;

    procedure DriveProject;

    implementation

    procedure TProjectThing.ProjectOwnMethod(ACount: Integer);
    begin
    end;

    procedure DriveProject;
    var
      PThing: TProjectThing;
    begin
      PThing := TProjectThing.Create;
      PThing.ProjectOwnMethod(1);
    end;

    end.
    ''';
  V12_SQL = '''
    CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
    INSERT INTO schema_meta(key, value) VALUES ('schema_version', '12');
    CREATE TABLE files (id INTEGER PRIMARY KEY, path TEXT NOT NULL UNIQUE,
      mtime_unix INTEGER NOT NULL, sha256 TEXT NOT NULL,
      parsed_at INTEGER NOT NULL, language TEXT NOT NULL);
    INSERT INTO files(path, mtime_unix, sha256, parsed_at, language) VALUES ('C:\nowhere\Stale.pas', 1, 'x', 1, 'delphi');
    CREATE TABLE symbols (id INTEGER PRIMARY KEY,
      file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,
      parent_id INTEGER REFERENCES symbols(id) ON DELETE CASCADE,
      kind TEXT NOT NULL, name TEXT NOT NULL, qualified_name TEXT NOT NULL,
      signature TEXT, modifiers TEXT, section TEXT, heritage TEXT,
      is_virtual INTEGER, start_line INTEGER NOT NULL, start_col INTEGER NOT NULL,
      end_line INTEGER NOT NULL, end_col INTEGER NOT NULL,
      impl_start_line INTEGER, impl_end_line INTEGER);
    CREATE TABLE refs (id INTEGER PRIMARY KEY,
      symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL,
      file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,
      kind TEXT NOT NULL, name_text TEXT NOT NULL,
      start_line INTEGER NOT NULL, start_col INTEGER NOT NULL,
      end_line INTEGER NOT NULL, end_col INTEGER NOT NULL);
    ''';

type
  /// <summary>One `.Migrate` site: the routine it is attributed to and its 1-based line.</summary>
  TSite = record
    Routine: string;
    Line: Integer;
  end;

  /// <summary>One editor session result.</summary>
  TSession = record
    Err: string;
    Hover: string;
  end;

/// <summary>MD5 of a file (Get-FileHash -Algorithm MD5).</summary>
function Md5(const pPath: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pPath);
end;

/// <summary>SQLite header offset 18: 2 = WAL, 1 = rollback journal; -1 when the file is shorter.</summary>
function HeaderWriteVersion(const pDb: string): Integer;
begin
  var Fs: TFileStream:= TFileStream.Create(pDb, fmOpenRead or fmShareDenyNone);
  try
    var Buf: TBytes;
    SetLength(Buf, HEADER_BYTE + 1);
    Result:= (if Fs.Read(Buf, Length(Buf)) < Length(Buf) then -1 else Buf[HEADER_BYTE]);
  finally
    Fs.Free;
  end;
end;

/// <summary>Size of the -wal sidecar, 0 when absent.</summary>
function SidecarBytes(const pDb: string): Int64;
begin
  Result:= (if TFile.Exists(pDb + '-wal') then TFile.GetSize(pDb + '-wal') else 0);
end;

/// <summary>Port of ConvertTo-PascalProjections.Code: // line comments, { } and (* *) comments (multi-line) and string literals are blanked to
/// spaces; the text length and every newline are preserved so line numbers survive.</summary>
function ProjectCode(const pText: string): string;  // dl:ok cyclomatic-complexity@acc7 -- REVIEWED 2026-12-08 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  var Chars: TArray<Char>:= pText.ToCharArray;
  var I: Integer:= 0;
  var N: Integer:= Length(Chars);
  while I < N do
  begin
    var C: Char:= Chars[I];
    if (C = '/') and (I + 1 < N) and (Chars[I + 1] = '/') then
    begin
      while (I < N) and (Chars[I] <> #10) do
      begin
        if Chars[I] <> #13 then
          Chars[I]:= ' ';
        Inc(I);
      end;
    end
    else if C = '{' then
    begin
      while (I < N) and (Chars[I] <> '}') do
      begin
        if (Chars[I] <> #10) and (Chars[I] <> #13) then
          Chars[I]:= ' ';
        Inc(I);
      end;
      if I < N then
      begin
        Chars[I]:= ' ';
        Inc(I);
      end;
    end
    else if (C = '(') and (I + 1 < N) and (Chars[I + 1] = '*') then
    begin
      Chars[I]:= ' ';
      Chars[I + 1]:= ' ';
      Inc(I, 2);
      while (I < N) and not ((Chars[I] = '*') and (I + 1 < N) and (Chars[I + 1] = ')')) do
      begin
        if (Chars[I] <> #10) and (Chars[I] <> #13) then
          Chars[I]:= ' ';
        Inc(I);
      end;
      if I + 1 < N then
      begin
        Chars[I]:= ' ';
        Chars[I + 1]:= ' ';
        Inc(I, 2);
      end;
    end
    else if C = '''' then
    begin
      Chars[I]:= ' ';
      Inc(I);
      while (I < N) and (Chars[I] <> #10) do
      begin
        if Chars[I] = '''' then
        begin
          if (I + 1 < N) and (Chars[I + 1] = '''') then
          begin
            Chars[I]:= ' ';
            Chars[I + 1]:= ' ';
            Inc(I, 2);
            Continue;
          end;
          Chars[I]:= ' ';
          Inc(I);
          Break;
        end;
        if Chars[I] <> #13 then
          Chars[I]:= ' ';
        Inc(I);
      end;
    end
    else
      Inc(I);
  end;
  Result:= string.Create(Chars);
end;

/// <summary>Find-MigrateSites / Find-MigrateSitesRawLines: pLines scanned line by line; pProject = True scans the CODE projection of the whole text.</summary>
function FindMigrateSites(const pLines: TArray<string>; pProject: Boolean): TArray<TSite>;  // dl:ok boolean-flag-parameter@b6c6 -- REVIEWED 2026-12-08 DTEST4F: test helper mirroring one runner function switch; splitting it would duplicate the session script
begin
  Result:= nil;
  var Lines: TArray<string>:= pLines;
  if pProject then
    Lines:= ProjectCode(string.Join(#10, pLines)).Split([#10]);
  var Cur: string:= '(before any routine)';
  for var I: Integer:= 0 to High(Lines) do
  begin
    var M: TMatch:= TRegEx.Match(Lines[I], '^(function|procedure|constructor|destructor)\s+([A-Za-z_][A-Za-z0-9_.]*)', [roIgnoreCase]);
    if M.Success then
      Cur:= M.Groups[2].Value;
    if TRegEx.IsMatch(Lines[I], '\.Migrate\b', [roIgnoreCase]) then
    begin
      var S: TSite;
      S.Routine:= Cur;
      S.Line:= I + 1;
      Result:= Result + [S];
    end;
  end;
end;

/// <summary>"routine@line, ..." of a site list.</summary>
function Sites2Str(const pSites: TArray<TSite>): string;
begin
  Result:= '';
  for var S: TSite in pSites do
    Result:= Result + (if Result = '' then '' else ', ') + S.Routine + '@' + IntToStr(S.Line);
end;

/// <summary>Make-V12: an empty file then the stale-schema script; True when sqlite accepted it.</summary>
function MakeV12(const pPath: string): Boolean;
begin
  TFile.WriteAllBytes(pPath, nil);
  TT4fSqlite.Exec(pPath, V12_SQL);
  Result:= True;
end;

/// <summary>The runners' Invoke-Session: a full editor session (everything a client sends in the first minute) against pDbs.</summary>
function InvokeSession(pFx: TC4Fx; const pDbs: array of string; const pUri, pText: string; pDeclLine, pDeclCol, pCallLine, pDotCol: Integer): TSession;  // dl:ok too-many-parameters@22a6 -- REVIEWED 2026-12-08 DTEST4F: helper mirrors the runner function arguments one for one
begin
  var Pos: string:= TT4fRpc.PosParams(pUri, pDeclLine, pDeclCol);
  var Stdin: string:= TS4.Hdr + TS4.Open(pUri, pText) +
    TT4fRpc.Frame(TT4fRpc.Msg(2, 'textDocument/hover', Pos)) +
    TT4fRpc.Frame(TT4fRpc.Msg(3, 'textDocument/definition', Pos)) +
    TT4fRpc.Frame(TT4fRpc.Msg(4, 'textDocument/references', Pos.Substring(0, Pos.Length - 1) + ',"context":{"includeDeclaration":true}}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(5, 'textDocument/completion', TT4fRpc.PosParams(pUri, pCallLine, pDotCol))) +
    TT4fRpc.Frame(TT4fRpc.Msg(6, 'workspace/symbol', '{"query":"Proj"}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + '}}')) + TS4.Tail(7);  // dl:ok magic-literal@2af2 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  var A: TArray<string>:= nil;
  for var D: string in pDbs do
    A:= A + ['--db', TT4fDb.Guard(D)];
  var R: TT4fRpcResult:= TS4.Lsp(pFx, A, Stdin);
  try
    Result.Err:= R.Proc.StdErr;
    Result.Hover:= '<NO REPLY>';
    if R.Response(2) <> nil then
    begin
      Result.Hover:= '';
      var V: TJSONValue:= R.ResultOf(2);
      if V is TJSONObject then
        Result.Hover:= TJSONObject(V).GetValue<string>('contents.value', '');
    end;
  finally
    R.Free;
  end;
end;

/// <summary>Index of the first line (0-based) of pLines that contains pNeedle.</summary>
function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I);
end;

procedure TDLT4fs4LspReaderGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4rg');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('projsrc\ProjUnit.pas', PROJ_SRC);
    var ProjFile: string:= Fx.P('projsrc\ProjUnit.pas');
    var ProjText: string:= Fx.Text('projsrc\ProjUnit.pas');
    var Lines: TArray<string>:= ProjText.Replace(#13#10, #10).Split([#10]);
    var DeclLine: Integer:= LineOf(Lines, 'procedure TProjectThing.ProjectOwnMethod(');
    var DeclCol: Integer:= Lines[DeclLine].IndexOf('.ProjectOwnMethod') + 3;  // dl:ok magic-literal@efab -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var CallLine: Integer:= LineOf(Lines, 'PThing.ProjectOwnMethod(1);');
    var DotCol: Integer:= Lines[CallLine].IndexOf('.') + 1;
    var Uri: string:= TS4.Uri(ProjFile);
    var Pristine: string:= Fx.P('pristine.sqlite');
    FRec.Add(ID_V1, TS2.Index(Fx, Fx.P('projsrc'), Pristine) = 0);
    FRec.Add(ID_V2, SidecarBytes(Pristine) = 0, 'wal bytes=' + IntToStr(SidecarBytes(Pristine)));
    FRec.Add(ID_V3, HeaderWriteVersion(Pristine) = 2, 'byte18=' + IntToStr(HeaderWriteVersion(Pristine)));
    var Files0: string:= TT4fSqlite.Scalar(Pristine, 'SELECT COUNT(*) FROM files').Trim;
    FRec.Add(ID_V4, StrToIntDef(Files0, 0) > 0, 'files=' + Files0);
    // C1: a WAL project DB survives a full session byte-identical
    var C1: string:= Fx.P('c1.sqlite');
    TFile.Copy(Pristine, C1);
    var Md5Before: string:= Md5(C1);
    var R1: TSession:= InvokeSession(Fx, [C1], Uri, ProjText, DeclLine, DeclCol, CallLine, DotCol);
    FRec.Add(ID_C1A, TS2.Rx(R1.Hover, HOVER_RX), 'got: [' + R1.Hover + ']');
    FRec.Add(ID_C1B, Md5(C1) = Md5Before, 'before=' + Md5Before + ' after=' + Md5(C1));
    FRec.Add(ID_C1C, SidecarBytes(C1) = 0, 'wal bytes=' + IntToStr(SidecarBytes(C1)));
    FRec.Add(ID_C1D, HeaderWriteVersion(C1) = 2);
    FRec.Add(ID_C1E, not TS2.Rx(R1.Err, 'could not open'), R1.Err);
    // C2: a rollback-journal DB is not converted to WAL by a reader
    var C2: string:= Fx.P('c2.sqlite');
    TFile.Copy(Pristine, C2);
    TT4fSqlite.Exec(C2, 'PRAGMA journal_mode=DELETE');
    FRec.Add(ID_C2A, HeaderWriteVersion(C2) = 1, 'byte18=' + IntToStr(HeaderWriteVersion(C2)));
    Md5Before:= Md5(C2);
    var R2: TSession:= InvokeSession(Fx, [C2], Uri, ProjText, DeclLine, DeclCol, CallLine, DotCol);
    FRec.Add(ID_C2B, TS2.Rx(R2.Hover, HOVER_RX), 'got: [' + R2.Hover + ']');
    FRec.Add(ID_C2C, HeaderWriteVersion(C2) = 1, 'byte18=' + IntToStr(HeaderWriteVersion(C2)));
    FRec.Add(ID_C2D, Md5(C2) = Md5Before, 'before=' + Md5Before + ' after=' + Md5(C2));
    // C3: a STALE-schema DB, named FIRST, is refused and left alone
    var V12: string:= Fx.P('v12.sqlite');
    FRec.Add(ID_C3A, MakeV12(V12) and TFile.Exists(V12));
    var C3Cur: string:= Fx.P('c3-current.sqlite');
    TFile.Copy(Pristine, C3Cur);
    var Md5V12: string:= Md5(V12);
    var Md5Cur: string:= Md5(C3Cur);
    var R3: TSession:= InvokeSession(Fx, [V12, C3Cur], Uri, ProjText, DeclLine, DeclCol, CallLine, DotCol);
    FRec.Add(ID_C3B, TS2.Rx(R3.Err, 'index schema v12 < v\d+') and R3.Err.ToLower.Contains(ExtractFileName(V12).ToLower), R3.Err);
    FRec.Add(ID_C3C, TS2.Rx(R3.Err, 'refus|not migrat|reader'));
    FRec.Add(ID_C3D, Md5(V12) = Md5V12, 'before=' + Md5V12 + ' after=' + Md5(V12));
    var Meta: string:= TT4fSqlite.Scalar(V12, 'SELECT value FROM schema_meta WHERE key = ''schema_version''').Trim;
    FRec.Add(ID_C3E, Meta = '12', 'schema_version=' + Meta);
    FRec.Add(ID_C3F, TS2.Rx(R3.Hover, HOVER_RX), 'got: [' + R3.Hover + ']');
    FRec.Add(ID_C3G, Md5(C3Cur) = Md5Cur);
    // PC: the sentinel can see a migrate
    var V12W: string:= Fx.P('v12-writable.sqlite');
    MakeV12(V12W);
    var Md5W: string:= Md5(V12W);
    FRec.Add(ID_PC1, TS2.Index(Fx, Fx.P('projsrc'), V12W) = 0);
    FRec.Add(ID_PC2, Md5(V12W) <> Md5W, 'before=' + Md5W + ' after=' + Md5(V12W));
    // S: static -- .Migrate reachable only from the ephemeral store
    var Synth: TArray<string>:= ['constructor TLSPServer.Create(const ADbPaths: TArray<string>);', 'begin', '  S:= TSQLiteSymbolStore.Create(Path);', '  S.Migrate;', 'end;',
      'function TLSPServer.BuildEphemeralStore(const APath: string; AStamp: TDateTime): Boolean;', 'begin', '  S.Migrate;', 'end;'];
    var Ctl: TArray<TSite>:= FindMigrateSites(Synth, True);
    FRec.Add(ID_S0, (Length(Ctl) = 2) and (Ctl[0].Routine = 'TLSPServer.Create') and (Ctl[1].Routine = EPHEMERAL), Sites2Str(Ctl));
    var Planted: TArray<string>:= ['/// <summary>Autodoc prose.</summary>', '/// <para>Calls: TSQLiteSymbolStore.Create, ISymbolStore.Migrate</para>',
      '/// <seealso cref="DRagLint.Storage.ISymbolStore.Migrate"/>', 'constructor TLSPServer.Create(const ADbPaths: TArray<string>);', 'begin',
      '  { a brace comment that spans lines and quotes a header at column 0:', 'procedure TLSPServer.ZzNotARoutine;', '    and names Store.Migrate before it closes }',
      '  // a line comment naming Store.Migrate', '  (* an old-style comment naming Store.Migrate *)', '  Writeln(''a string literal naming Store.Migrate'');',
      '  S:= TSQLiteSymbolStore.Create(Path);', '  S.Migrate;', 'end;'];
    var Pl: TArray<TSite>:= FindMigrateSites(Planted, True);
    FRec.Add(ID_S0A, (Length(Pl) = 1) and (Pl[0].Line = PLANT_LINE), 'sites: ' + Sites2Str(Pl));
    FRec.Add(ID_S0B, (Length(Pl) >= 1) and (Pl[High(Pl)].Routine = 'TLSPServer.Create'),
      'last site attributed to: ' + (if Length(Pl) >= 1 then Pl[High(Pl)].Routine else '(none)'));
    var Raw: TArray<TSite>:= FindMigrateSites(Planted, False);
    FRec.Add(ID_S0C, (Length(Raw) > 1) and (Raw[High(Raw)].Routine = 'TLSPServer.ZzNotARoutine'), 'raw-line sites: ' + Sites2Str(Raw));
    var SrcLines: TArray<string>:= TFile.ReadAllText(TDLPaths.Repo('src\lsp\DRagLint.LSP.Server.pas')).Replace(#13#10, #10).Split([#10]);
    var Sites: TArray<TSite>:= FindMigrateSites(SrcLines, True);
    FRec.Add(ID_S1, Length(Sites) > 0);
    var Outside: TArray<TSite>:= nil;
    for var S: TSite in Sites do
      if S.Routine <> EPHEMERAL then
        Outside:= Outside + [S];
    FRec.Add(ID_S2, Length(Outside) = 0, Sites2Str(Outside));
    var CtorFrom: Integer:= -1;
    var OprFrom: Integer:= -1;
    for var I: Integer:= 0 to High(SrcLines) do
    begin
      if (CtorFrom < 0) and TRegEx.IsMatch(SrcLines[I], '^constructor TLSPServer\.Create\(const ADbPaths', [roIgnoreCase]) then
        CtorFrom:= I;
      if (OprFrom < 0) and TRegEx.IsMatch(SrcLines[I], '^(class )?function TLSPServer\.OpenReaderStore\(', [roIgnoreCase]) then
        OprFrom:= I;
    end;
    var CtorBody: string:= '';
    var OprBody: string:= '';
    if CtorFrom >= 0 then
    begin
      var To1: Integer:= CtorFrom;
      while (To1 < Length(SrcLines)) and not TRegEx.IsMatch(SrcLines[To1], '^end;', [roIgnoreCase]) do
        Inc(To1);
      CtorBody:= string.Join(#10, Copy(SrcLines, CtorFrom, To1 - CtorFrom + 1));
    end;
    if OprFrom >= 0 then
    begin
      var To2: Integer:= OprFrom;
      while (To2 < Length(SrcLines)) and not TRegEx.IsMatch(SrcLines[To2], '^end;', [roIgnoreCase]) do
        Inc(To2);
      OprBody:= string.Join(#10, Copy(SrcLines, OprFrom, To2 - OprFrom + 1));
    end;
    FRec.Add(ID_S3, CtorFrom >= 0, 'from=' + IntToStr(CtorFrom));
    FRec.Add(ID_S4, TS2.Rx(CtorBody, 'OpenReaderStore\(\s*Path\s*(,\s*FLane\s*)?\)') and TS2.Rx(OprBody, 'TSQLiteSymbolStore\.Create\(\s*APath\s*,[^)]*True\s*\)'));
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspReaderGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspReaderGuardTest.T1LspReaderGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspReaderGuardCheck', [ID_V1, ID_V2, ID_V3, ID_V4, ID_C1A, ID_C1B, ID_C1C, ID_C1D, ID_C1E, ID_C2A, ID_C2B, ID_C2C, ID_C2D, ID_C3A,
    ID_C3B, ID_C3C, ID_C3D, ID_C3E, ID_C3F, ID_C3G, ID_PC1, ID_PC2, ID_S0, ID_S0A, ID_S0B, ID_S0C, ID_S1, ID_S2, ID_S3, ID_S4]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspReaderGuardTest);

end.
