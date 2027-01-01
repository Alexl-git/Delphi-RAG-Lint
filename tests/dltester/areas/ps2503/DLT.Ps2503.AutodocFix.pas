unit DLT.Ps2503.AutodocFix;

/// <summary>Twin of run_v1531_AUTODOCFIX.ps1 (the review of lane v153 AUTODOC): a one-file index into a stamped DB never commits a DB-level fingerprint the other files were not parsed under (STAMP), takes the DB's platform / config / preprocess (BUILD) and the project's include path and constants (CTX), and refuses when the build cannot be reproduced; `document --apply` refuses an index no run finished (OPEN) or whose rescan failed (RESCAN); multi-line strings (TRIPLE), slashes-only summaries (SLASH), the doc-damage guard (GUARD), doc + banner + blank + declaration (GAP / STRIP) and comments between an attribute and its heading (TAMPER).</summary>
/// <remarks>Check for check with the runner: the same labels, in the same order, over the same fixture projects. The engine is SPAWNED (TDLProcess, the runner's `&amp; $Exe`), because the checks read exit codes, per-process refusals and one environment switch (DRAGLINT_DOC_SELFTEST_DAMAGE). The runner's stamp edits (tests\DlSqlite.ps1 over the engine's sqlite3.dll) are FireDAC SQLite statements here. One scratch folder per fixture run; nothing outside it is written.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1531_AUTODOCFIX.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2503')]
  TDLPs2503AutodocFixTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every section of the runner once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check label, as the runner prints it.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2503AutodocFixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  System.StrUtils,
  System.Variants,
  Winapi.Windows,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common;

const
  SYMS: array[0..3] of string = ('OnlyDebug', 'OnlyWin64', 'OnlyInc', 'OnlyLevel');
  FORMS: array[0..3] of string = ('--unit', '--qname', '--project', 'document-all');
  KEYS: array[0..1] of string = ('resolver_fingerprint', 'indexer_fingerprint');
  TAMPER_SYMS: array[0..3] of string = ('InlineBrace', 'StarLine', 'TwoLines', 'StarTwo');
  BANNER_30 = 30;
  BANNER_40 = 40;
  ENV_DAMAGE = 'DRAGLINT_DOC_SELFTEST_DAMAGE';

type
  /// <summary>One run of the runner's sections over one scratch folder.</summary>
  TAdfRun = class
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
    FCode: Integer;
    FLast: string;
    procedure NewProject(const pRoot: string);
    function Eng(const pArgs: array of string): string;
    procedure Quiet(const pArgs: array of string);
    procedure Chk(const pId: string; pOk: Boolean; const pDetail: string = '');
    procedure SecStamp;
    procedure SecRescan;
    procedure SecKeep;
    procedure SecMain;
    procedure SecBuild;
    procedure SecBuildLoose;
    procedure SecOpen;
    procedure SecTriple;
    procedure SecDocName;
    procedure SecSlash;
    procedure SecGuard;
    procedure SecGap;
    procedure SecStrip2;
    procedure SecTamper;
  public
    /// <summary>Makes the scratch folder.</summary>
    /// <param name="pRec">The recorder every check goes to.</param>
    constructor Create(pRec: TC4Rec);
    /// <summary>Drops the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>Runs every section in the runner's order.</summary>
    procedure Run;
  end;

function Ids: TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    L.Add('STAMP control: the project index is Win64 Debug');
    for var S: string in SYMS do
    begin
      L.Add('STAMP control: --project sees ' + S);
    end;
    L.AddRange(['STAMP control: the tamper is seen', 'STAMP a rescan after a define change leaves the DB fingerprint',
      'STAMP the next index --project re-parses the stale files', 'STAMP an older extractor: the one file is parsed',
      'STAMP an older extractor: the DB fingerprint stays the older one', 'STAMP an older extractor: index --project then finishes and stamps',
      'STAMP one file does not close an interrupted --rebuild']);
    for var F: string in FORMS do
    begin
      L.Add('RESCAN control ' + F + ' : the tamper is seen and its rescan fails');
      L.Add('RESCAN ' + F + ' --apply is refused, nothing written');
    end;
    L.AddRange(['RESCAN a dry run WARNs and goes on', 'RESCAN control: after index --project the same --apply writes',
      'KEEP control: the DB is Win32 Release', 'KEEP document --project --reindex keeps platform and config', 'KEEP and parses as Win32 Release',
      'MAIN control: indexed as Win64 Debug', 'MAIN one file is taken with the project build', 'MAIN control: no .dproj on disk is still refused',
      'BUILD plain index <file>: parsed, exit 0', 'BUILD plain index <file> keeps the project fingerprint']);
    L.AddRange(['BUILD plain index <file> still sees OnlyDebug', 'BUILD plain index <file> still sees OnlyWin64',
      'CTX plain index <file> still sees OnlyInc', 'CTX plain index <file> still sees OnlyLevel', 'CTX and not the other branch',
      'BUILD a DB copy outside _D-RAG keeps the fingerprint too']);
    for var S: string in SYMS do
    begin
      L.Add('BUILD the copy still sees ' + S);
    end;
    L.AddRange(['BUILD no project file left: refused, naming index --project', 'BUILD refused: the rows stay',
      'BUILD control: --platform Win32 stamped win32', 'BUILD control: the tamper is seen (Win32 DB)',
      'BUILD a doc rescan keeps the Win32 stamp of a Win64-marked project', 'BUILD and parses as Win32',
      'BUILD an explicit other platform into a project DB is refused', 'BUILD control: a folder DB still takes one file',
      'BUILD one file keeps the platform of a folder DB',
      'BUILD an explicit other platform: taken for the file, the folder DB is not stamped Win32',
      'BUILD the next folder run re-parses just that file', 'BUILD control: an ad-hoc DB is stamped and takes a second file']);
    for var K: string in KEYS do
    begin
      L.Add('OPEN no ' + K + ' : a dry run WARNs');
      L.Add('OPEN no ' + K + ' : --apply is refused, nothing written');
    end;
    L.AddRange(['OPEN a killed ad-hoc first run: the refusal names --project, a folder and --rebuild', 'OPEN it says is running or did not finish',
      'OPEN one file does not promise that a plain index records the build', 'OPEN control: index <file> --rebuild finishes it',
      'OPEN control: a finished index is documented, no WARN',
      'TRIPLE CAfterParen is named after/in a multi-line string: silent', 'TRIPLE CAfterBrace is named after/in a multi-line string: silent',
      'TRIPLE CInTriple is named after/in a multi-line string: silent', 'TRIPLE control: CDead (a comment after the strings only) is reported',
      'DOCNAME unused-public-symbol: FromLMT (only doc comments name it) is reported', 'DOCNAME control: unused-public-symbol: Used (called) is silent',
      'DOCNAME unused-global: CDocNamed (only doc comments name it) is reported',
      'SLASH a slashes-only summary is dropped, facts stay', 'SLASH control: a human summary holding slashes stays',
      'GUARD a write that deletes a banner is refused, the file restored', 'GUARD control: the same write without the damage passes',
      'GAP doc + banner + blank + decl: one block, the summary kept, the facts in it', 'GAP pass 2 is a no-op',
      'STRIP --qname removes what apply wrote above a banner', 'STRIP --qname takes its own facts', 'STRIP --qname leaves the block above the banner',
      'TAMPER comments between an attribute and its heading are not tampering']);
    for var S: string in TAMPER_SYMS do
    begin
      L.Add('TAMPER ' + S + ' (decorated, commented) is documented above its attribute');
    end;
    L.Add('TAMPER no edit was refused');
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

constructor TAdfRun.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= TC4Fx.Create('ps2503autodocfix');
end;

destructor TAdfRun.Destroy;
begin
  FFx.Free;
  inherited Destroy;
end;

procedure TAdfRun.Chk(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

procedure TAdfRun.Quiet(const pArgs: array of string);
begin
  FLast:= Eng(pArgs);
end;

function TAdfRun.Eng(const pArgs: array of string): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, pArgs, FFx.Work);
  FCode:= R.ExitCode;
  Result:= R.Both.Replace(#13#10, #10);
end;

/// <summary>Ordinal, case-sensitive equality (the runner's -ceq / -eq on file text and stamps).</summary>
function Same(const pA, pB: string): Boolean;
begin
  Result:= string.CompareOrdinal(pA, pB) = 0;
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function RxC(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

function Txt(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII).Replace(#13#10, #10);
end;

procedure ExecSql(const pDb, pSql: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL(pSql);
    C.Close;
  finally
    C.Free;
  end;
end;

function Meta(const pDb, pKey: string): string;
begin
  Result:= '';
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var V: Variant:= C.ExecSQLScalar('select value from schema_meta where key = :K', [pKey]);
    if not VarIsNull(V) then
    begin
      Result:= VarToStr(V);
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

procedure SetMeta(const pDb, pKey, pValue: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL('insert or replace into schema_meta(key,value) values(:K,:V)', [pKey, (if pValue = '-' then '' else pValue)]);
    C.Close;
  finally
    C.Free;
  end;
end;

function Fp(const pDb: string): string;
begin
  Result:= Meta(pDb, 'indexer_fingerprint');
end;

function Names(const pDb: string): string;
begin
  Result:= '';
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var Qry: TFDQuery:= TFDQuery.Create(nil);
    try
      Qry.Connection:= C;
      Qry.Open('select name from symbols');
      while not Qry.Eof do
      begin
        Result:= Result + (if Result = '' then '' else ' ') + Qry.Fields[0].AsString;
        Qry.Next;
      end;
    finally
      Qry.Free;
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

procedure CopyDb(const pFrom, pTo: string);
begin
  for var X: string in ['', '-wal', '-shm'] do
  begin
    if TFile.Exists(pFrom + X) then
      TFile.Copy(pFrom + X, pTo + X, True);
  end;
end;

procedure Tamper(const pPath, pOld, pNew: string);
begin
  var When: TDateTime:= TFile.GetLastWriteTimeUtc(pPath);
  TFile.WriteAllText(pPath, TFile.ReadAllText(pPath).Replace(pOld, pNew), TEncoding.ASCII);
  TFile.SetLastWriteTimeUtc(pPath, When);
end;

procedure Touch(const pPath: string);
begin
  TFile.AppendAllText(pPath, #13#10, TEncoding.ASCII);
end;

procedure ReplaceIn(const pPath, pOld, pNew: string);
begin
  TFile.WriteAllText(pPath, TFile.ReadAllText(pPath).Replace(pOld, pNew), TEncoding.ASCII);
end;

procedure WriteBack(const pPath, pLfText: string);
begin
  TFile.WriteAllText(pPath, pLfText.Replace(#10, #13#10), TEncoding.ASCII);
end;

function Units(const pRoot: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(TPath.Combine(pRoot, 'app'), '*.pas');
  TArray.Sort<string>(Files, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(ExtractFileName(pA), ExtractFileName(pB));
    end));
  Result:= '';
  for var F: string in Files do
  begin
    Result:= Result + (if Result = '' then '' else #10) + ExtractFileName(F) + #10 + Txt(F);
  end;
end;

/// <summary>Fixture text keeps ~ where it needs a single quote (a multi-line literal cannot hold runs of them).</summary>
function Q(const pText: string): string;
begin
  Result:= pText.Replace('~', '''');
end;

procedure TAdfRun.NewProject(const pRoot: string);
begin
  TDirectory.CreateDirectory(FFx.P(pRoot + '\app\_D-RAG'));
  TDirectory.CreateDirectory(FFx.P(pRoot + '\elsewhere\a\b\c\d\inc'));
  FFx.Put(pRoot + '\elsewhere\a\b\c\d\inc\farinc1531.inc', '{$DEFINE FROMINC}'#10);
  FFx.Put(pRoot + '\app\P.dpr', '''
    program P;
    uses
      uK in 'uK.pas',
      uA in 'uA.pas',
      uB in 'uB.pas';
    begin
      Go;
    end.
    ''');
  FFx.Put(pRoot + '\app\P.dproj', '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
      <PropertyGroup><MainSource>P.dpr</MainSource><Config Condition="'$(Config)'==''">Debug</Config><Platform Condition="'$(Platform)'==''">Win64</Platform></PropertyGroup>
      <PropertyGroup><DCC_UnitSearchPath>..\elsewhere\a\b\c\d\inc;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>
      <PropertyGroup Condition="'$(Config)'=='Debug' or '$(Cfg_1)'!=''"><Cfg_1>true</Cfg_1></PropertyGroup>
      <PropertyGroup Condition="'$(Cfg_1)'!=''"><DCC_Define>MYDEBUG;$(DCC_Define)</DCC_Define></PropertyGroup>
      <ItemGroup><DelphiCompile Include="P.dpr"><MainSource>MainSource</MainSource></DelphiCompile><DCCReference Include="uK.pas"/><DCCReference Include="uA.pas"/><DCCReference Include="uB.pas"/></ItemGroup>
    </Project>
    ''');
  FFx.Put(pRoot + '\app\uK.pas', '''
    unit uK;

    interface

    const
      KLevel = 5;

    implementation

    end.
    ''');
  FFx.Put(pRoot + '\app\uA.pas', '''
    unit uA;

    interface

    {$I farinc1531.inc}

    uses
      uK;

    type
      EOne = class(TObject);

    {$IFDEF MYDEBUG}
    procedure OnlyDebug;
    {$ENDIF}
    {$IFDEF WIN64}
    procedure OnlyWin64;
    {$ENDIF}
    {$IFDEF FROMINC}
    procedure OnlyInc;
    {$ENDIF}
    {$IF KLevel > 3}
    procedure OnlyLevel;
    {$ELSE}
    procedure OnlyLow;
    {$IFEND}
    procedure Always;

    implementation

    {$IFDEF MYDEBUG}
    procedure OnlyDebug;
    begin
    end;
    {$ENDIF}
    {$IFDEF WIN64}
    procedure OnlyWin64;
    begin
    end;
    {$ENDIF}
    {$IFDEF FROMINC}
    procedure OnlyInc;
    begin
    end;
    {$ENDIF}
    {$IF KLevel > 3}
    procedure OnlyLevel;
    begin
    end;
    {$ELSE}
    procedure OnlyLow;
    begin
    end;
    {$IFEND}

    procedure Always;
    begin
      Writeln('a');
    end;

    end.
    ''');
  FFx.Put(pRoot + '\app\uB.pas', '''
    unit uB;

    interface

    procedure Go;
    {$IFDEF MYOTHER}
    procedure OnlyOther;
    {$ENDIF}

    implementation

    uses
      uA;

    {$IFDEF MYOTHER}
    procedure OnlyOther;
    begin
    end;
    {$ENDIF}

    procedure Go;
    begin
      Always;
    end;

    end.
    ''');
end;

procedure TAdfRun.SecStamp;
begin
  var R: string:= 'stamp';
  var Db: string:= FFx.P(R + '\app\_D-RAG\P.sqlite');
  var Dproj: string:= FFx.P(R + '\app\P.dproj');
  var UA: string:= FFx.P(R + '\app\uA.pas');
  NewProject(R);
  Quiet(['index', '--project', Dproj, '--db', Db]);
  var Fp0: string:= Fp(Db);
  var N0: string:= Names(Db);
  Chk('STAMP control: the project index is Win64 Debug', Rx(Fp0, 'plat=win64;cfg=debug;defs='), Fp0);
  for var S: string in SYMS do
  begin
    Chk('STAMP control: --project sees ' + S, Rx(N0, '\b' + S + '\b'), N0);
  end;
  ReplaceIn(Dproj, 'MYDEBUG;', 'MYDEBUG;MYOTHER;');
  Tamper(UA, 'EOne', 'ETwo');
  var D: string:= Eng(['document', '--unit', UA, '--db', Db]);
  Chk('STAMP control: the tamper is seen', Rx(D, 'look unchanged by timestamp'), D);
  Chk('STAMP a rescan after a define change leaves the DB fingerprint', Same(Fp(Db), Fp0), Fp(Db));
  var P: string:= Eng(['index', '--project', Dproj, '--db', Db]);
  Chk('STAMP the next index --project re-parses the stale files', Rx(P, 'uB\.pas -> \d+ symbols') and Rx(Names(Db), '\bOnlyOther\b'), P);
  var Fp1: string:= Fp(Db);
  var Old: string:= TRegEx.Replace(Fp1, '^v=[^;]*', 'v=1.0.0-alpha');
  SetMeta(Db, 'indexer_fingerprint', Old);
  ExecSql(Db, 'update files set indexed_at_fingerprint=''' + Old.Replace('''', '''''') + '''');
  Touch(UA);
  var O: string:= Eng(['index', UA, '--db', Db]);
  Chk('STAMP an older extractor: the one file is parsed', (FCode = 0) and Rx(O, 'uA\.pas -> \d+ symbols'), O);
  Chk('STAMP an older extractor: the DB fingerprint stays the older one', Same(Fp(Db), Old), Fp(Db));
  P:= Eng(['index', '--project', Dproj, '--db', Db]);
  Chk('STAMP an older extractor: index --project then finishes and stamps', Same(Fp(Db), Fp1), Fp(Db) + ' || ' + P);
  SetMeta(Db, 'rebuild_in_progress', '1');
  Touch(UA);
  Quiet(['index', UA, '--db', Db]);
  Chk('STAMP one file does not close an interrupted --rebuild', Same(Meta(Db, 'rebuild_in_progress'), '1'), Meta(Db, 'rebuild_in_progress'));
end;

procedure TAdfRun.SecRescan;
begin
  var R: string:= 'rescan';
  var Db: string:= FFx.P(R + '\app\_D-RAG\P.sqlite');
  var Dproj: string:= FFx.P(R + '\app\P.dproj');
  var UA: string:= FFx.P(R + '\app\uA.pas');
  NewProject(R);
  Quiet(['index', '--project', Dproj, '--db', Db]);
  ReplaceIn(Dproj, 'MYDEBUG;', 'MYDEBUG;MYOTHER;');
  Tamper(UA, 'EOne', 'ETwo');
  var Before: string:= Units(FFx.P(R));
  for var F: string in FORMS do
  begin
    var A: TArray<string>;
    case IndexStr(F, FORMS) of
      0: A:= ['document', '--unit', UA];
      1: A:= ['document', '--qname', 'uA.Always'];
      2: A:= ['document', '--project', Dproj];
    else
      A:= ['document-all'];
    end;
    var D: string:= Eng(A + ['--apply', '--no-backup', '--db', Db]);
    Chk('RESCAN control ' + F + ' : the tamper is seen and its rescan fails', Rx(D, 'look unchanged by timestamp') and Rx(D, 'refusing to index one file'), D);
    Chk('RESCAN ' + F + ' --apply is refused, nothing written',
      (FCode = 1) and Rx(D, 'doc: REFUSED -- the rescan of') and (Same(Units(FFx.P(R)), Before)), 'exit=' + IntToStr(FCode) + ' ' + D);
  end;
  var D: string:= Eng(['document', '--unit', UA, '--db', Db]);
  Chk('RESCAN a dry run WARNs and goes on', (FCode = 0) and Rx(D, 'doc: WARN -- the rescan of'), 'exit=' + IntToStr(FCode) + ' ' + D);
  Quiet(['index', '--project', Dproj, '--db', Db, '--force-reparse']);
  D:= Eng(['document', '--unit', UA, '--apply', '--no-backup', '--db', Db]);
  Chk('RESCAN control: after index --project the same --apply writes', (FCode = 0) and (not Same(Units(FFx.P(R)), Before)), 'exit=' + IntToStr(FCode) + ' ' + D);
end;

procedure TAdfRun.SecKeep;
begin
  var R: string:= 'keep';
  var Db: string:= FFx.P(R + '\app\_D-RAG\P.sqlite');
  var Dproj: string:= FFx.P(R + '\app\P.dproj');
  NewProject(R);
  Quiet(['index', '--project', Dproj, '--db', Db, '--platform', 'Win32', '--build-config', 'Release']);
  var Fp0: string:= Fp(Db);
  Chk('KEEP control: the DB is Win32 Release', Rx(Fp0, 'plat=win32;cfg=release;'), Fp0);
  var D: string:= Eng(['document', '--project', Dproj, '--apply', '--no-backup', '--reindex', '--db', Db]);
  Chk('KEEP document --project --reindex keeps platform and config', (FCode = 0) and (Same(Fp(Db), Fp0)), 'exit=' + IntToStr(FCode) + ' ' + Fp(Db) + ' ' + D);
  Chk('KEEP and parses as Win32 Release', not Rx(Names(Db), '\bOnly(Win64|Debug)\b'), Names(Db));
end;

procedure TAdfRun.SecMain;
begin
  var R: string:= 'mainsrc';
  var Dproj: string:= FFx.P(R + '\app\Other.dproj');
  var UA: string:= FFx.P(R + '\app\uA.pas');
  var Db: string:= FFx.P('main.sqlite');
  NewProject(R);
  TFile.Move(FFx.P(R + '\app\P.dproj'), Dproj);
  Quiet(['index', '--project', Dproj, '--db', Db]);
  var Fp0: string:= Fp(Db);
  Chk('MAIN control: indexed as Win64 Debug', Rx(Fp0, 'plat=win64;cfg=debug;'), Fp0);
  Touch(UA);
  var O: string:= Eng(['index', UA, '--db', Db]);
  Chk('MAIN one file is taken with the project build', (FCode = 0) and Rx(O, 'uA\.pas -> \d+ symbols') and (Same(Fp(Db), Fp0)) and Rx(Names(Db), '\bOnlyDebug\b'),
    'exit=' + IntToStr(FCode) + ' ' + O);
  TFile.Move(Dproj, Dproj + '.away');
  Touch(UA);
  O:= Eng(['index', UA, '--db', Db]);
  Chk('MAIN control: no .dproj on disk is still refused', (FCode = 2) and Rx(O, 'not on disk'), 'exit=' + IntToStr(FCode) + ' ' + O);
end;

procedure TAdfRun.SecBuild;
begin
  var R: string:= 'build';
  var Db: string:= FFx.P(R + '\app\_D-RAG\P.sqlite');
  var Dproj: string:= FFx.P(R + '\app\P.dproj');
  var UA: string:= FFx.P(R + '\app\uA.pas');
  NewProject(R);
  Quiet(['index', '--project', Dproj, '--db', Db]);
  var Fp0: string:= Fp(Db);
  var CopyPath: string:= FFx.P('copy.sqlite');
  CopyDb(Db, CopyPath);
  var Db3: string:= FFx.P('P3.sqlite');
  CopyDb(Db, Db3);
  Touch(UA);
  var O: string:= Eng(['index', UA, '--db', Db]);
  Chk('BUILD plain index <file>: parsed, exit 0', (FCode = 0) and Rx(O, 'uA\.pas -> \d+ symbols'), O);
  Chk('BUILD plain index <file> keeps the project fingerprint', Same(Fp(Db), Fp0), Fp(Db));
  var N: string:= Names(Db);
  Chk('BUILD plain index <file> still sees OnlyDebug', Rx(N, '\bOnlyDebug\b'), N);
  Chk('BUILD plain index <file> still sees OnlyWin64', Rx(N, '\bOnlyWin64\b'), N);
  Chk('CTX plain index <file> still sees OnlyInc', Rx(N, '\bOnlyInc\b'), N);
  Chk('CTX plain index <file> still sees OnlyLevel', Rx(N, '\bOnlyLevel\b'), N);
  Chk('CTX and not the other branch', not Rx(N, '\bOnlyLow\b'), N);
  O:= Eng(['index', UA, '--db', CopyPath]);
  N:= Names(CopyPath);
  Chk('BUILD a DB copy outside _D-RAG keeps the fingerprint too', (Same(Fp(CopyPath), Fp0)) and Rx(O, 'uA\.pas -> \d+ symbols'), Fp(CopyPath) + ' ' + O);
  for var S: string in SYMS do
  begin
    Chk('BUILD the copy still sees ' + S, Rx(N, '\b' + S + '\b'), N);
  end;
  TFile.Move(Dproj, Dproj + '.away');
  O:= Eng(['index', UA, '--db', Db3]);
  Chk('BUILD no project file left: refused, naming index --project', (FCode = 2) and Rx(O, 'index --project') and (Same(Fp(Db3), Fp0)), 'exit=' + IntToStr(FCode) + ' ' + O);
  Chk('BUILD refused: the rows stay', Rx(Names(Db3), '\bOnlyDebug\b'), Names(Db3));
  TFile.Move(Dproj + '.away', Dproj);
  var Db32: string:= FFx.P('P32.sqlite');
  Quiet(['index', '--project', Dproj, '--db', Db32, '--platform', 'Win32']);
  var Fp32: string:= Fp(Db32);
  Chk('BUILD control: --platform Win32 stamped win32', Rx(Fp32, 'plat=win32;cfg=debug'), Fp32);
  Tamper(UA, 'EOne', 'ETwo');
  var D: string:= Eng(['document', '--unit', UA, '--db', Db32]);
  Chk('BUILD control: the tamper is seen (Win32 DB)', Rx(D, 'look unchanged by timestamp'), D);
  Chk('BUILD a doc rescan keeps the Win32 stamp of a Win64-marked project', Same(Fp(Db32), Fp32), Fp(Db32));
  Chk('BUILD and parses as Win32', (not Rx(Names(Db32), '\bOnlyWin64\b')) and Rx(Names(Db32), '\bETwo\b'), Names(Db32));
  O:= Eng(['index', UA, '--db', Db32, '--platform', 'Win64', '--force-reparse']);
  Chk('BUILD an explicit other platform into a project DB is refused', (FCode = 2) and Rx(O, 'index --project') and (Same(Fp(Db32), Fp32)), 'exit=' + IntToStr(FCode) + ' ' + O);
  SecBuildLoose;
end;

procedure TAdfRun.SecBuildLoose;
begin
  var Dir: string:= FFx.P('loose');
  for var U: string in ['uL1', 'uL2'] do
  begin
    FFx.Put('loose\' + U + '.pas', 'unit ' + U + ';'#10#10'interface'#10#10'{$IFDEF WIN64}'#10'procedure Only64' + U + ';'#10'{$ENDIF}'#10'procedure Any' + U +
      ';'#10#10'implementation'#10#10'procedure Any' + U + ';'#10'begin'#10'end;'#10#10'end.'#10);
  end;
  var Ldb: string:= FFx.P('loose.sqlite');
  Quiet(['index', Dir, '--db', Ldb, '--platform', 'Win64']);
  var Lfp: string:= Fp(Ldb);
  ReplaceIn(Dir + '\uL1.pas', 'AnyuL1', 'RenameduL1');
  var O: string:= Eng(['index', Dir + '\uL1.pas', '--db', Ldb]);
  Chk('BUILD control: a folder DB still takes one file', (FCode = 0) and Rx(Names(Ldb), '\bRenameduL1\b'), O);
  Chk('BUILD one file keeps the platform of a folder DB', (Same(Fp(Ldb), Lfp)) and Rx(Names(Ldb), '\bOnly64uL1\b'), Fp(Ldb));
  Touch(Dir + '\uL1.pas');
  O:= Eng(['index', Dir + '\uL1.pas', '--db', Ldb, '--platform', 'Win32']);
  Chk('BUILD an explicit other platform: taken for the file, the folder DB is not stamped Win32',
    (FCode = 0) and (not Rx(Fp(Ldb), 'plat=win32')) and (not Rx(Names(Ldb), '\bOnly64uL1\b')), Fp(Ldb) + ' ' + O);
  O:= Eng(['index', Dir, '--db', Ldb, '--platform', 'Win64']);
  Chk('BUILD the next folder run re-parses just that file',
    Rx(O, 'uL1\.pas -> \d+ symbols') and (not Rx(O, 'uL2\.pas -> \d+ symbols')) and (Same(Fp(Ldb), Lfp)) and Rx(Names(Ldb), '\bOnly64uL1\b'), Fp(Ldb) + ' ' + O);
  var Adb: string:= FFx.P('adhoc.sqlite');
  Quiet(['index', Dir + '\uL1.pas', '--db', Adb]);
  var A1: string:= Fp(Adb);
  Quiet(['index', Dir + '\uL2.pas', '--db', Adb]);
  Chk('BUILD control: an ad-hoc DB is stamped and takes a second file', Rx(A1, 'plat=') and (Same(Fp(Adb), A1)) and Rx(Names(Adb), '\bAnyuL2\b'), A1 + ' | ' + Fp(Adb));
end;

procedure TAdfRun.SecOpen;
begin
  var ODb: string:= FFx.P('open.sqlite');
  var ODir: string:= FFx.P('open');
  var UO: string:= ODir + '\uO.pas';
  FFx.Put('open\uO.pas', '''
    unit uO;

    interface

    procedure Work;
    procedure Caller;

    implementation

    procedure Work;
    begin
      Writeln('x');
    end;

    procedure Caller;
    begin
      Work;
    end;

    end.
    ''' + #10);
  Quiet(['index', ODir, '--db', ODb]);
  var Before: string:= Txt(UO);
  for var K: string in KEYS do
  begin
    var Keep: string:= Meta(ODb, K);
    SetMeta(ODb, K, '-');
    var D: string:= Eng(['document', '--unit', UO, '--db', ODb]);
    Chk('OPEN no ' + K + ' : a dry run WARNs', Rx(D, 'doc: WARN -- .*did not finish'), D);
    D:= Eng(['document', '--unit', UO, '--apply', '--no-backup', '--db', ODb]);
    Chk('OPEN no ' + K + ' : --apply is refused, nothing written', (FCode = 1) and Rx(D, 'doc: REFUSED') and (Same(Txt(UO), Before)), 'exit=' + IntToStr(FCode) + ' ' + D);
    WriteBack(UO, Before);
    SetMeta(ODb, K, Keep);
  end;
  var KDb: string:= FFx.P('killed.sqlite');
  Quiet(['index', UO, '--db', KDb]);
  SetMeta(KDb, 'indexer_fingerprint', '-');
  var D: string:= Eng(['document', '--unit', UO, '--apply', '--no-backup', '--db', KDb]);
  Chk('OPEN a killed ad-hoc first run: the refusal names --project, a folder and --rebuild',
    (FCode = 1) and Rx(D, 'index --project') and Rx(D, 'index <folder>') and Rx(D, '--rebuild'), D);
  Chk('OPEN it says is running or did not finish', Rx(D, 'is running or did not finish'), D);
  var O: string:= Eng(['index', UO, '--db', KDb]);
  Chk('OPEN one file does not promise that a plain index records the build', not Rx(O, 'the next plain index records it'), O);
  Quiet(['index', UO, '--rebuild', '--db', KDb]);
  D:= Eng(['document', '--unit', UO, '--db', KDb]);
  Chk('OPEN control: index <file> --rebuild finishes it', (FCode = 0) and (not Rx(D, 'did not finish')), D);
  Quiet(['index', ODir, '--db', ODb]);
  D:= Eng(['document', '--unit', UO, '--apply', '--no-backup', '--db', ODb]);
  Chk('OPEN control: a finished index is documented, no WARN', (FCode = 0) and (not Rx(D, 'did not finish')) and (not Same(Txt(UO), Before)), D);
end;

procedure TAdfRun.SecTriple;
begin
  var TDir: string:= FFx.P('triple');
  var TDb: string:= FFx.P('triple.sqlite');
  FFx.Put('triple\uT.pas', Q('''
    unit uT;

    interface

    const
      CAfterParen = 10;
      CAfterBrace = 35;
      CInTriple   = 47;
      CDead       = 58;

    procedure Run;

    implementation

    procedure Run;
    var
      S: string;
    begin
      S:= ~~~
        select COUNT(*) as CInTriple from T
        it~s {
        ~~~;
      Writeln(S);
    end;

    {$IF CAfterParen > 1}
    {$IFEND}
    procedure OneB;
    begin
      Writeln(~~~~~
        { ~~~
        (*
        ~~~~~);
    end;

    {$IF CAfterBrace > 1}
    {$IFEND}
    procedure Two;
    var
      S: string;
    begin
      S:= ~~~ x~~~ + ~~; { CDead }
    end;

    end.
    '''));
  Quiet(['index', TDir, '--db', TDb]);
  var TConfig: string:= FFx.P('triple.json'); { the constants stand in the interface part (2.18) }
  WriteBack(TConfig, '{"params":{"unused-global":{"sections":"all"}}}');
  var G: string:= Eng(['lint-all', '--db', TDb, '--config', TConfig, '--rule', 'unused-global', '--quiet']);
  for var X: string in ['CAfterParen', 'CAfterBrace', 'CInTriple'] do
  begin
    Chk('TRIPLE ' + X + ' is named after/in a multi-line string: silent', not Rx(G, 'const ' + X + ' \('), G);
  end;
  Chk('TRIPLE control: CDead (a comment after the strings only) is reported', Rx(G, 'const CDead \('), G);
end;

procedure TAdfRun.SecDocName;
begin
  var NDir: string:= FFx.P('docname');
  var NDb: string:= FFx.P('docname.sqlite');
  FFx.Put('docname\uN1.pas', '''
    unit uN1;

    interface

    const
      CDocNamed = 1;

    function FromLMT(const S: string): string;
    procedure Used;

    implementation

    function FromLMT(const S: string): string;
    begin
      Result:= S;
    end;

    procedure Used;
    begin
    end;

    end.
    ''' + #10);
  FFx.Put('docname\uN2.pas', '''
    unit uN2;

    interface

    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: uN1.FromLMT, FromLMT, uN1.CDocNamed, CDocNamed</para>
    /// <seealso cref="uN1.FromLMT"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Go;

    implementation

    uses
      uN1;

    procedure Go;
    begin
      Used;
    end;

    end.
    ''' + #10);
  Quiet(['index', NDir, '--db', NDb]);
  var G: string:= Eng(['lint-all', '--db', NDb, '--rule', 'unused-public-symbol', '--quiet']);
  Chk('DOCNAME unused-public-symbol: FromLMT (only doc comments name it) is reported', Rx(G, 'FromLMT'), G);
  Chk('DOCNAME control: unused-public-symbol: Used (called) is silent', not Rx(G, '\bUsed\b is not'), G);
  var NConfig: string:= FFx.P('docname.json'); { CDocNamed stands in the interface part (2.18) }
  WriteBack(NConfig, '{"params":{"unused-global":{"sections":"all"}}}');
  G:= Eng(['lint-all', '--db', NDb, '--config', NConfig, '--rule', 'unused-global', '--quiet']);
  Chk('DOCNAME unused-global: CDocNamed (only doc comments name it) is reported', Rx(G, 'const CDocNamed \('), G);
end;

procedure TAdfRun.SecSlash;
begin
  var SDir: string:= FFx.P('slash');
  var SDb: string:= FFx.P('slash.sqlite');
  var SU: string:= SDir + '\uS.pas';
  FFx.Put('slash\uS.pas', '''
    unit uS;

    interface

    /// <summary>//////////////////</summary>
    procedure Hurt;

    /// <summary>Reads a //server/share path or a/b.</summary>
    procedure Human;

    implementation

    procedure Hurt;
    begin
      Human;
    end;

    procedure Human;
    begin
      Hurt;
    end;

    end.
    ''');
  Quiet(['index', SDir, '--db', SDb]);
  Quiet(['document', '--unit', SU, '--apply', '--no-backup', '--db', SDb]);
  var T: string:= Txt(SU);
  Chk('SLASH a slashes-only summary is dropped, facts stay', (not RxC(T, '<summary>/')) and RxC(T, '(?s)interface.*<remarks>.*procedure Hurt;'), T);
  Chk('SLASH control: a human summary holding slashes stays', T.Contains('<summary>Reads a //server/share path or a/b.</summary>'), T);
end;

procedure TAdfRun.SecGuard;
begin
  var GDir: string:= FFx.P('guard');
  var GDb: string:= FFx.P('guard.sqlite');
  var GU: string:= GDir + '\uG.pas';
  var Bar: string:= StringOfChar('/', BANNER_40);
  FFx.Put('guard\uG.pas', 'unit uG;'#10#10'interface'#10#10 + Bar + #10#10'procedure Work;'#10'procedure Caller;'#10#10'implementation'#10#10 +
    'procedure Work;'#10'begin'#10'  Writeln(''x'');'#10'end;'#10#10'procedure Caller;'#10'begin'#10'  Work;'#10'end;'#10#10'end.'#10);
  Quiet(['index', GDir, '--db', GDb]);
  var Before: string:= Txt(GU);
  var D: string;
  SetEnvironmentVariable(ENV_DAMAGE, 'banner');
  try
    D:= Eng(['document', '--unit', GU, '--apply', '--no-backup', '--db', GDb]);
  finally
    SetEnvironmentVariable(ENV_DAMAGE, nil);
  end;
  Chk('GUARD a write that deletes a banner is refused, the file restored', (FCode <> 0) and Rx(D, 'doc apply REFUSED') and (Same(Txt(GU), Before)),
    'exit=' + IntToStr(FCode) + ' ' + D);
  WriteBack(GU, Before);
  Quiet(['index', GDir, '--db', GDb]);
  D:= Eng(['document', '--unit', GU, '--apply', '--no-backup', '--db', GDb]);
  Chk('GUARD control: the same write without the damage passes', (FCode = 0) and Rx(D, 'documented, \d+ edit') and Txt(GU).Contains(Bar + #10), D);
end;

procedure TAdfRun.SecGap;
begin
  var BDir: string:= FFx.P('gap');
  var BDb: string:= FFx.P('gap.sqlite');
  var Bar: string:= StringOfChar('/', BANNER_30);
  var SP: string:= BDir + '\uG2.pas';
  FFx.Put('gap\uG2.pas', '''
    unit uG2;

    interface

    /// <summary>Documented above a banner.</summary>
    @BAR@

    procedure Gap;

    /// <summary>Plain one.</summary>
    procedure Plain;

    implementation

    procedure Gap;
    begin
      Plain;
    end;

    procedure Plain;
    begin
      Gap;
    end;

    end.
    '''.Replace('@BAR@', Bar));
  Quiet(['index', BDir, '--db', BDb]);
  Quiet(['document', '--unit', SP, '--apply', '--no-backup', '--db', BDb]);
  var T: string:= Txt(SP);
  var Head: string:= T.Substring(0, T.IndexOf('procedure Gap;'));
  Chk('GAP doc + banner + blank + decl: one block, the summary kept, the facts in it',
    RxC(Head, '(?s)<summary>Documented above a banner\.</summary>\n/// <remarks>.*</remarks>\n' + Bar + '\n\n$'), Head);
  Quiet(['index', BDir, '--db', BDb]);
  var D: string:= Eng(['document', '--unit', SP, '--db', BDb]);
  Chk('GAP pass 2 is a no-op', Rx(D, 'nothing to document'), D);
  D:= Eng(['document', '--qname', 'uG2.Gap', '--strip', '--apply', '--no-backup', '--db', BDb]);
  T:= Txt(SP);
  Head:= T.Substring(0, T.IndexOf('procedure Gap;'));
  Chk('STRIP --qname removes what apply wrote above a banner',
    RxC(Head, 'interface\n\n/// <summary>Documented above a banner\.</summary>\n' + Bar + '\n\n$'), D + ' || ' + Head);
  SecStrip2;
end;

procedure TAdfRun.SecStrip2;
begin
  var S2: string:= FFx.P('strip2');
  var S2Db: string:= FFx.P('strip2.sqlite');
  var Bar: string:= StringOfChar('/', BANNER_30);
  FFx.Put('strip2\uS2.pas', '''
    unit uS2;

    interface

    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: SomethingElse</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    @BAR@
    /// <summary>Own.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: Mine</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Own;

    implementation

    procedure Own;
    begin
    end;

    end.
    '''.Replace('@BAR@', Bar));
  Quiet(['index', S2, '--db', S2Db]);
  var D: string:= Eng(['document', '--qname', 'uS2.Own', '--strip', '--apply', '--no-backup', '--db', S2Db]);
  var T: string:= Txt(S2 + '\uS2.pas');
  Chk('STRIP --qname takes its own facts', RxC(T, '<summary>Own\.</summary>\nprocedure Own;'), D + ' || ' + T);
  Chk('STRIP --qname leaves the block above the banner', T.Contains('Calls: SomethingElse'), T);
end;

procedure TAdfRun.SecTamper;
begin
  var MDir: string:= FFx.P('tam');
  var MDb: string:= FFx.P('tam.sqlite');
  var MU: string:= MDir + '\uM.pas';
  FFx.Put('tam\uM.pas', '''
    unit uM;

    interface

    type
      MarkAttribute = class(TCustomAttribute)
      end;

      TM = class
      public
        [Mark] { inline } procedure InlineBrace;
        [Mark]
        (* a star comment *)
        procedure StarLine;
        [Mark]
        { a brace comment
          over two lines }
        procedure TwoLines;
        [Mark]
        (* a star comment
           over two lines *) procedure StarTwo;
      end;

    implementation

    procedure TM.InlineBrace;
    begin
      StarLine;
    end;

    procedure TM.StarLine;
    begin
      TwoLines;
    end;

    procedure TM.TwoLines;
    begin
      StarTwo;
    end;

    procedure TM.StarTwo;
    begin
      InlineBrace;
    end;

    end.
    ''');
  Quiet(['index', MDir, '--db', MDb]);
  var D: string:= Eng(['document', '--unit', MU, '--db', MDb]);
  Chk('TAMPER comments between an attribute and its heading are not tampering', not Rx(D, 'look unchanged by timestamp'), D);
  D:= Eng(['document', '--unit', MU, '--apply', '--no-backup', '--db', MDb]);
  var T: string:= Txt(MU);
  for var S: string in TAMPER_SYMS do
  begin
    Chk('TAMPER ' + S + ' (decorated, commented) is documented above its attribute', Rx(T, '</remarks>\n    \[Mark\][^;]*procedure ' + S + ';'), D + ' || ' + T);
  end;
  Chk('TAMPER no edit was refused', not Rx(D, 'REFUSED'), D);
end;

procedure TAdfRun.Run;
begin
  SecStamp;
  SecRescan;
  SecKeep;
  SecMain;
  SecBuild;
  SecOpen;
  SecTriple;
  SecDocName;
  SecSlash;
  SecGuard;
  SecGap;
  SecTamper;
end;

procedure TDLPs2503AutodocFixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Run: TAdfRun:= TAdfRun.Create(FRec);
  try
    Run.Run;
  finally
    Run.Free;
  end;
end;

procedure TDLPs2503AutodocFixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2503AutodocFixTest.TPs2503AutodocFixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2503AutodocFixCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLPs2503AutodocFixTest);

end.
