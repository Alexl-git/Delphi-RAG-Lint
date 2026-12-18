unit DLT.T2i1.AutodocFix;

/// <summary>Twin of run_v1531_AUTODOCFIX.ps1 (the review of lane v153 AUTODOC): STAMP a one-file index into a stamped DB never commits a DB-level fingerprint the other files were not parsed under; RESCAN `document --apply` is refused when the rescan of a tampered file failed (a dry run WARNs); KEEP `document --project --reindex` keeps platform and config; MAIN a project whose MainSource is not named like its .dproj; BUILD / CTX the one-file index takes platform, config and preprocess from the DB's stored fingerprint (and refuses naming `index --project` when it cannot); OPEN `document --apply` refuses an index no run finished; TRIPLE a multi-line string is one string; DOCNAME doc comments alone do not make a symbol used; SLASH a slashes-only summary is dropped; GUARD a write that deletes a banner is refused; GAP / STRIP doc + banner + blank + declaration is one block; TAMPER comments between an attribute and its heading are not tampering.</summary>
/// <remarks>One test case per Check of the runner (see the registry below). The runner's SQLite edits and reads (schema_meta stamps, files.indexed_at_fingerprint, symbol names) are FireDAC SQLite statements on scratch DBs, opened only while no engine runs. Every engine call runs in-process (or as the exe) through TC4Fx.Run from the scratch folder; the GUARD check sets DRAGLINT_DOC_SELFTEST_DAMAGE around one call and clears it. Category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1531_AUTODOCFIX.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1AutodocFixTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FCode: Integer;
    function Run(const pArgs: array of string): string;
    function Text(const pRel: string): string;
    procedure Tamper(const pRel, pOld, pNew: string);
    procedure Touch(const pRel: string);
    procedure ReplaceIn(const pRel, pOld, pNew: string);
    function Units(const pRoot: string): string;
    procedure NewProject(const pRoot: string);
    procedure Chk(const pId: string; pOk: Boolean; const pDetail: string = '');
    procedure StampSection;
    procedure RescanKeepMainSection;
    procedure BuildSection;
    procedure OpenSection;
    procedure TripleDocnameSection;
    procedure SlashGuardGapSection;
    procedure TamperSection;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure A1AutodocFixCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Generics.Collections,
  System.Classes,
  System.IOUtils,
  System.Variants,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.T4f.Common;

const
  MK = '/// <!-- drag-lint:auto ';
  P_DPR = '''''''
    program P;
    uses
      uK in 'uK.pas',
      uA in 'uA.pas',
      uB in 'uB.pas';
    begin
      Go;
    end.
    ''''''';
  P_DPROJ = '''''''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
      <PropertyGroup><MainSource>P.dpr</MainSource><Config Condition="'$(Config)'==''">Debug</Config><Platform Condition="'$(Platform)'==''">Win64</Platform></PropertyGroup>
      <PropertyGroup><DCC_UnitSearchPath>..\elsewhere\a\b\c\d\inc;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>
      <PropertyGroup Condition="'$(Config)'=='Debug' or '$(Cfg_1)'!=''"><Cfg_1>true</Cfg_1></PropertyGroup>
      <PropertyGroup Condition="'$(Cfg_1)'!=''"><DCC_Define>MYDEBUG;$(DCC_Define)</DCC_Define></PropertyGroup>
      <ItemGroup><DelphiCompile Include="P.dpr"><MainSource>MainSource</MainSource></DelphiCompile><DCCReference Include="uK.pas"/><DCCReference Include="uA.pas"/><DCCReference Include="uB.pas"/></ItemGroup>
    </Project>
    ''''''';
  UK_PAS = '''''''
    unit uK;

    interface

    const
      KLevel = 5;

    implementation

    end.
    ''''''';
  UA_PAS = '''''''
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
    ''''''';
  UB_PAS = '''''''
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
    ''''''';
  UT_PAS = '''''''
    unit uT;

    interface

    const
      CAfterParen = 1;
      CAfterBrace = 2;
      CInTriple   = 4;
      CDead       = 5;

    procedure Run;

    implementation

    procedure Run;
    var
      S: string;
    begin
      S:= '''
        select COUNT(*) as CInTriple from T
        it's {
        ''';
      Writeln(S);
    end;

    {$IF CAfterParen > 1}
    {$IFEND}
    procedure OneB;
    begin
      Writeln('''''
        { '''
        (*
        ''''');
    end;

    {$IF CAfterBrace > 1}
    {$IFEND}
    procedure Two;
    var
      S: string;
    begin
      S:= ''' x''' + ''; { CDead }
    end;

    end.
    ''''''';
  UN1_PAS = 'unit uN1;'#10#10'interface'#10#10'const'#10'  CDocNamed = 1;'#10#10'function FromLMT(const S: string): string;'#10'procedure Used;'#10#10'implementation'#10#10 +
    'function FromLMT(const S: string): string;'#10'begin'#10'  Result:= S;'#10'end;'#10#10'procedure Used;'#10'begin'#10'end;'#10#10'end.'#10;
  UN2_PAS = 'unit uN2;'#10#10'interface'#10#10'/// <remarks>'#10 + MK + 'BEGIN -->'#10'/// <para>Calls: uN1.FromLMT, FromLMT, uN1.CDocNamed, CDocNamed</para>'#10 +
    '/// <seealso cref="uN1.FromLMT"/>'#10 + MK + 'END -->'#10'/// </remarks>'#10'procedure Go;'#10#10'implementation'#10#10'uses'#10'  uN1;'#10#10 +
    'procedure Go;'#10'begin'#10'  Used;'#10'end;'#10#10'end.'#10;
  US_PAS = '''''''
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
    ''''''';
  UM_PAS = '''''''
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
    ''''''';
  UO_PAS = 'unit uO;'#10#10'interface'#10#10'procedure Work;'#10'procedure Caller;'#10#10'implementation'#10#10'procedure Work;'#10'begin'#10'  Writeln(''x'');'#10'end;'#10#10 +
    'procedure Caller;'#10'begin'#10'  Work;'#10'end;'#10#10'end.'#10;
  TWO_RE = '\bOnly(Win64|Debug)\b';
  GUARD_BANNER_LEN = 40;
  GAP_BANNER_LEN = 30;

/// <summary>PowerShell -match: a case-insensitive regular expression search.</summary>
function Mt(const pText, pRe: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRe, [roIgnoreCase]);
end;

function Bar(pN: Integer): string;
begin
  Result:= StringOfChar('/', pN);
end;

function Connect(const pDb: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  Result.DriverName:= 'SQLite';
  Result.Params.Values['Database']:= TT4fDb.Guard(pDb);
  Result.LoginPrompt:= False;
  Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-12-18 TESTCONVBS: a TFDConnection, not a dataset; the caller frees it in its own finally
end;

function TDLT2i1AutodocFixTest.Run(const pArgs: array of string): string;
begin
  var R: TC4Res:= FFx.Run(pArgs);
  FCode:= R.Code;
  Result:= R.Out.Replace(#13#10, #10).TrimRight([#10]);
end;

function TDLT2i1AutodocFixTest.Text(const pRel: string): string;
begin
  Result:= FFx.Text(pRel).Replace(#13#10, #10);
end;

function Meta(const pDb, pKey: string): string;
begin
  var C: TFDConnection:= Connect(pDb);
  try
    var V: Variant:= C.ExecSQLScalar('SELECT value FROM schema_meta WHERE key = :k', [pKey]);
    Result:= (if VarIsNull(V) or VarIsEmpty(V) then '' else VarToStr(V));
  finally
    C.Free;
  end;
end;

procedure SetMeta(const pDb, pKey, pValue: string);
begin
  var C: TFDConnection:= Connect(pDb);
  try
    C.ExecSQL('INSERT OR REPLACE INTO schema_meta(key, value) VALUES (:k, :v)', [pKey, (if pValue = '-' then '' else pValue)]);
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
  var C: TFDConnection:= Connect(pDb);
  try
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.Open('SELECT name FROM symbols');
      while not Q.Eof do
      begin
        Result:= Result + (if Result = '' then '' else ' ') + Q.Fields[0].AsString;
        Q.Next;
      end;
    finally
      Q.Close;
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

procedure ExecDb(const pDb, pSql: string);
begin
  var C: TFDConnection:= Connect(pDb);
  try
    C.ExecSQL(pSql);
  finally
    C.Free;
  end;
end;

procedure CopyDb(const pFrom, pTo: string);
begin
  for var X: string in ['', '-wal', '-shm'] do
    if TFile.Exists(pFrom + X) then
      TFile.Copy(pFrom + X, pTo + X, True);
end;

procedure TDLT2i1AutodocFixTest.Tamper(const pRel, pOld, pNew: string);
begin
  var Path: string:= FFx.P(pRel);
  var When: TDateTime:= TFile.GetLastWriteTimeUtc(Path);
  TFile.WriteAllText(Path, TFile.ReadAllText(Path, TEncoding.ASCII).Replace(pOld, pNew), TEncoding.ASCII);
  TFile.SetLastWriteTimeUtc(Path, When);
end;

procedure TDLT2i1AutodocFixTest.Touch(const pRel: string);
begin
  TFile.AppendAllText(FFx.P(pRel), #13#10, TEncoding.ASCII);
end;

procedure TDLT2i1AutodocFixTest.ReplaceIn(const pRel, pOld, pNew: string);
begin
  var Path: string:= FFx.P(pRel);
  TFile.WriteAllText(Path, TFile.ReadAllText(Path, TEncoding.ASCII).Replace(pOld, pNew), TEncoding.ASCII);
end;

function TDLT2i1AutodocFixTest.Units(const pRoot: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(FFx.P(pRoot + '\app'), '*.pas');
  TArray.Sort<string>(Files);
  Result:= '';
  for var F: string in Files do
    Result:= Result + (if Result = '' then '' else #10) + ExtractFileName(F) + #10 + TFile.ReadAllText(F, TEncoding.ASCII).Replace(#13#10, #10);
end;

procedure TDLT2i1AutodocFixTest.NewProject(const pRoot: string);
begin
  TDirectory.CreateDirectory(FFx.P(pRoot + '\app\_D-RAG'));
  FFx.Put(pRoot + '\elsewhere\a\b\c\d\inc\farinc1531.inc', '{$DEFINE FROMINC}'#10);
  FFx.Put(pRoot + '\app\P.dpr', P_DPR);
  FFx.Put(pRoot + '\app\P.dproj', P_DPROJ);
  FFx.Put(pRoot + '\app\uK.pas', UK_PAS);
  FFx.Put(pRoot + '\app\uA.pas', UA_PAS);
  FFx.Put(pRoot + '\app\uB.pas', UB_PAS);
end;

procedure TDLT2i1AutodocFixTest.Chk(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

procedure TDLT2i1AutodocFixTest.StampSection;
begin
  var R: string:= FFx.P('stamp');
  NewProject('stamp');
  var Db: string:= R + '\app\_D-RAG\P.sqlite';
  var Dproj: string:= R + '\app\P.dproj';
  Run(['index', '--project', Dproj, '--db', Db]);
  var Fp0: string:= Fp(Db);
  var N0: string:= Names(Db);
  Chk('STAMP control: the project index is Win64 Debug', Mt(Fp0, 'plat=win64;cfg=debug;defs='), Fp0);
  for var N: string in ['OnlyDebug', 'OnlyWin64', 'OnlyInc', 'OnlyLevel'] do
    Chk('STAMP control: --project sees ' + N, Mt(N0, '\b' + N + '\b'), N0);
  ReplaceIn('stamp\app\P.dproj', 'MYDEBUG;', 'MYDEBUG;MYOTHER;');
  Tamper('stamp\app\uA.pas', 'EOne', 'ETwo');
  var D: string:= Run(['document', '--unit', R + '\app\uA.pas', '--db', Db]);
  Chk('STAMP control: the tamper is seen', Mt(D, 'look unchanged by timestamp'), D);
  Chk('STAMP a rescan after a define change leaves the DB fingerprint', SameText(Fp(Db), Fp0), Fp(Db));
  var P: string:= Run(['index', '--project', Dproj, '--db', Db]);
  Chk('STAMP the next index --project re-parses the stale files', Mt(P, 'uB\.pas -> \d+ symbols') and Mt(Names(Db), '\bOnlyOther\b'), P);
  // an older extractor's stamp: the one file is refreshed, the DB stays marked as older
  var Fp1: string:= Fp(Db);
  var Old: string:= TRegEx.Replace(Fp1, '^v=[^;]*', 'v=1.0.0-alpha');
  SetMeta(Db, 'indexer_fingerprint', Old);
  ExecDb(Db, 'UPDATE files SET indexed_at_fingerprint = ''' + Old.Replace('''', '''''') + '''');
  Touch('stamp\app\uA.pas');
  var O: string:= Run(['index', R + '\app\uA.pas', '--db', Db]);
  Chk('STAMP an older extractor: the one file is parsed', (FCode = 0) and Mt(O, 'uA\.pas -> \d+ symbols'), O);
  Chk('STAMP an older extractor: the DB fingerprint stays the older one', SameText(Fp(Db), Old), Fp(Db));
  P:= Run(['index', '--project', Dproj, '--db', Db]);
  Chk('STAMP an older extractor: index --project then finishes and stamps', SameText(Fp(Db), Fp1), Fp(Db) + ' || ' + P);
  // an unfinished --rebuild is not closed by one file
  SetMeta(Db, 'rebuild_in_progress', '1');
  Touch('stamp\app\uA.pas');
  Run(['index', R + '\app\uA.pas', '--db', Db]);
  Chk('STAMP one file does not close an interrupted --rebuild', SameText(Meta(Db, 'rebuild_in_progress'), '1'), Meta(Db, 'rebuild_in_progress'));
end;

procedure TDLT2i1AutodocFixTest.RescanKeepMainSection;
begin
  // RESCAN (review 2, item 1)
  var R: string:= FFx.P('rescan');
  NewProject('rescan');
  var Db: string:= R + '\app\_D-RAG\P.sqlite';
  var Dproj: string:= R + '\app\P.dproj';
  Run(['index', '--project', Dproj, '--db', Db]);
  ReplaceIn('rescan\app\P.dproj', 'MYDEBUG;', 'MYDEBUG;MYOTHER;');
  Tamper('rescan\app\uA.pas', 'EOne', 'ETwo');
  var Before: string:= Units('rescan');
  var FormNames: TArray<string>:= ['--unit', '--qname', '--project', 'document-all'];
  var Forms: TArray<TArray<string>>:= [
    ['document', '--unit', R + '\app\uA.pas'], ['document', '--qname', 'uA.Always'], ['document', '--project', Dproj], ['document-all']];
  for var I: Integer:= 0 to High(FormNames) do
  begin
    var D: string:= Run(Forms[I] + ['--apply', '--no-backup', '--db', Db]);
    Chk('RESCAN control ' + FormNames[I] + ' : the tamper is seen and its rescan fails',
      Mt(D, 'look unchanged by timestamp') and Mt(D, 'refusing to index one file'), D);
    Chk('RESCAN ' + FormNames[I] + ' --apply is refused, nothing written',
      (FCode = 1) and Mt(D, 'doc: REFUSED -- the rescan of') and SameStr(Units('rescan'), Before), 'exit=' + IntToStr(FCode) + ' ' + D);
  end;
  var D: string:= Run(['document', '--unit', R + '\app\uA.pas', '--db', Db]);
  Chk('RESCAN a dry run WARNs and goes on', (FCode = 0) and Mt(D, 'doc: WARN -- the rescan of'), 'exit=' + IntToStr(FCode) + ' ' + D);
  Run(['index', '--project', Dproj, '--db', Db, '--force-reparse']);
  D:= Run(['document', '--unit', R + '\app\uA.pas', '--apply', '--no-backup', '--db', Db]);
  Chk('RESCAN control: after index --project the same --apply writes', (FCode = 0) and not SameStr(Units('rescan'), Before), 'exit=' + IntToStr(FCode) + ' ' + D);

  // KEEP (review 2, item 2)
  R:= FFx.P('keep');
  NewProject('keep');
  Db:= R + '\app\_D-RAG\P.sqlite';
  Dproj:= R + '\app\P.dproj';
  Run(['index', '--project', Dproj, '--db', Db, '--platform', 'Win32', '--build-config', 'Release']);
  var Fp0: string:= Fp(Db);
  Chk('KEEP control: the DB is Win32 Release', Mt(Fp0, 'plat=win32;cfg=release;'), Fp0);
  D:= Run(['document', '--project', Dproj, '--apply', '--no-backup', '--reindex', '--db', Db]);
  Chk('KEEP document --project --reindex keeps platform and config', (FCode = 0) and SameText(Fp(Db), Fp0), 'exit=' + IntToStr(FCode) + ' ' + Fp(Db) + ' ' + D);
  Chk('KEEP and parses as Win32 Release', not Mt(Names(Db), TWO_RE), Names(Db));

  // MAIN (review 2, item 5)
  R:= FFx.P('mainsrc');
  NewProject('mainsrc');
  Dproj:= R + '\app\Other.dproj';
  TFile.Move(R + '\app\P.dproj', Dproj);
  Db:= FFx.P('main.sqlite');
  Run(['index', '--project', Dproj, '--db', Db]);
  Fp0:= Fp(Db);
  Chk('MAIN control: indexed as Win64 Debug', Mt(Fp0, 'plat=win64;cfg=debug;'), Fp0);
  Touch('mainsrc\app\uA.pas');
  var O: string:= Run(['index', R + '\app\uA.pas', '--db', Db]);
  Chk('MAIN one file is taken with the project build', (FCode = 0) and Mt(O, 'uA\.pas -> \d+ symbols') and SameText(Fp(Db), Fp0) and Mt(Names(Db), '\bOnlyDebug\b'),
    'exit=' + IntToStr(FCode) + ' ' + O);
  TFile.Move(Dproj, Dproj + '.away');
  Touch('mainsrc\app\uA.pas');
  O:= Run(['index', R + '\app\uA.pas', '--db', Db]);
  Chk('MAIN control: no .dproj on disk is still refused', (FCode = 2) and Mt(O, 'not on disk'), 'exit=' + IntToStr(FCode) + ' ' + O);
end;

procedure TDLT2i1AutodocFixTest.BuildSection;
begin
  var R: string:= FFx.P('build');
  NewProject('build');
  var Db: string:= R + '\app\_D-RAG\P.sqlite';
  var Dproj: string:= R + '\app\P.dproj';
  Run(['index', '--project', Dproj, '--db', Db]);
  var Fp0: string:= Fp(Db);
  var Copy_: string:= FFx.P('copy.sqlite');
  CopyDb(Db, Copy_);
  var Db3: string:= FFx.P('P3.sqlite');
  CopyDb(Db, Db3);
  Touch('build\app\uA.pas');
  var O: string:= Run(['index', R + '\app\uA.pas', '--db', Db]);
  Chk('BUILD plain index <file>: parsed, exit 0', (FCode = 0) and Mt(O, 'uA\.pas -> \d+ symbols'), O);
  Chk('BUILD plain index <file> keeps the project fingerprint', SameText(Fp(Db), Fp0), Fp(Db));
  var N: string:= Names(Db);
  for var X: string in ['OnlyDebug', 'OnlyWin64'] do
    Chk('BUILD plain index <file> still sees ' + X, Mt(N, '\b' + X + '\b'), N);
  for var X: string in ['OnlyInc', 'OnlyLevel'] do
    Chk('CTX plain index <file> still sees ' + X, Mt(N, '\b' + X + '\b'), N);
  Chk('CTX and not the other branch', not Mt(N, '\bOnlyLow\b'), N);
  O:= Run(['index', R + '\app\uA.pas', '--db', Copy_]);
  N:= Names(Copy_);
  Chk('BUILD a DB copy outside _D-RAG keeps the fingerprint too', SameText(Fp(Copy_), Fp0) and Mt(O, 'uA\.pas -> \d+ symbols'), Fp(Copy_) + ' ' + O);
  for var X: string in ['OnlyDebug', 'OnlyWin64', 'OnlyInc', 'OnlyLevel'] do
    Chk('BUILD the copy still sees ' + X, Mt(N, '\b' + X + '\b'), N);
  TFile.Move(Dproj, Dproj + '.away');
  O:= Run(['index', R + '\app\uA.pas', '--db', Db3]);
  Chk('BUILD no project file left: refused, naming index --project', (FCode = 2) and Mt(O, 'index --project') and SameText(Fp(Db3), Fp0),
    'exit=' + IntToStr(FCode) + ' ' + O);
  Chk('BUILD refused: the rows stay', Mt(Names(Db3), '\bOnlyDebug\b'), Names(Db3));
  TFile.Move(Dproj + '.away', Dproj);
  // the IDE indexes with --platform <active>: the .dproj marker says Win64, the DB is Win32
  var Db32: string:= FFx.P('P32.sqlite');
  Run(['index', '--project', Dproj, '--db', Db32, '--platform', 'Win32']);
  var Fp32: string:= Fp(Db32);
  Chk('BUILD control: --platform Win32 stamped win32', Mt(Fp32, 'plat=win32;cfg=debug'), Fp32);
  Tamper('build\app\uA.pas', 'EOne', 'ETwo');
  var D: string:= Run(['document', '--unit', R + '\app\uA.pas', '--db', Db32]);
  Chk('BUILD control: the tamper is seen (Win32 DB)', Mt(D, 'look unchanged by timestamp'), D);
  Chk('BUILD a doc rescan keeps the Win32 stamp of a Win64-marked project', SameText(Fp(Db32), Fp32), Fp(Db32));
  Chk('BUILD and parses as Win32', not Mt(Names(Db32), '\bOnlyWin64\b') and Mt(Names(Db32), '\bETwo\b'), Names(Db32));
  O:= Run(['index', R + '\app\uA.pas', '--db', Db32, '--platform', 'Win64', '--force-reparse']);
  Chk('BUILD an explicit other platform into a project DB is refused', (FCode = 2) and Mt(O, 'index --project') and SameText(Fp(Db32), Fp32),
    'exit=' + IntToStr(FCode) + ' ' + O);
  // controls: no project stamp
  var Dir: string:= FFx.P('loose');
  for var U: string in ['uL1', 'uL2'] do
    FFx.Put('loose\' + U + '.pas', 'unit ' + U + ';'#10#10'interface'#10#10'{$IFDEF WIN64}'#10'procedure Only64' + U + ';'#10'{$ENDIF}'#10'procedure Any' + U +
      ';'#10#10'implementation'#10#10'procedure Any' + U + ';'#10'begin'#10'end;'#10#10'end.'#10);
  var Ldb: string:= FFx.P('loose.sqlite');
  Run(['index', Dir, '--db', Ldb, '--platform', 'Win64']);
  var Lfp: string:= Fp(Ldb);
  ReplaceIn('loose\uL1.pas', 'AnyuL1', 'RenameduL1');
  O:= Run(['index', Dir + '\uL1.pas', '--db', Ldb]);
  Chk('BUILD control: a folder DB still takes one file', (FCode = 0) and Mt(Names(Ldb), '\bRenameduL1\b'), O);
  Chk('BUILD one file keeps the platform of a folder DB', SameText(Fp(Ldb), Lfp) and Mt(Names(Ldb), '\bOnly64uL1\b'), Fp(Ldb));
  Touch('loose\uL1.pas');
  O:= Run(['index', Dir + '\uL1.pas', '--db', Ldb, '--platform', 'Win32']);
  Chk('BUILD an explicit other platform: taken for the file, the folder DB is not stamped Win32',
    (FCode = 0) and not Mt(Fp(Ldb), 'plat=win32') and not Mt(Names(Ldb), '\bOnly64uL1\b'), Fp(Ldb) + ' ' + O);
  O:= Run(['index', Dir, '--db', Ldb, '--platform', 'Win64']);
  Chk('BUILD the next folder run re-parses just that file',
    Mt(O, 'uL1\.pas -> \d+ symbols') and not Mt(O, 'uL2\.pas -> \d+ symbols') and SameText(Fp(Ldb), Lfp) and Mt(Names(Ldb), '\bOnly64uL1\b'), Fp(Ldb) + ' ' + O);
  var Adb: string:= FFx.P('adhoc.sqlite');
  Run(['index', Dir + '\uL1.pas', '--db', Adb]);
  var A1: string:= Fp(Adb);
  Run(['index', Dir + '\uL2.pas', '--db', Adb]);
  Chk('BUILD control: an ad-hoc DB is stamped and takes a second file', Mt(A1, 'plat=') and SameText(Fp(Adb), A1) and Mt(Names(Adb), '\bAnyuL2\b'), A1 + ' | ' + Fp(Adb));
end;

procedure TDLT2i1AutodocFixTest.OpenSection;
begin
  var ODb: string:= FFx.P('open.sqlite');
  var ODir: string:= FFx.P('open');
  FFx.Put('open\uO.pas', UO_PAS);
  Run(['index', ODir, '--db', ODb]);
  var Before: string:= Text('open\uO.pas');
  for var Key: string in ['resolver_fingerprint', 'indexer_fingerprint'] do
  begin
    var Keep: string:= Meta(ODb, Key);
    SetMeta(ODb, Key, '-');
    var D: string:= Run(['document', '--unit', ODir + '\uO.pas', '--db', ODb]);
    Chk('OPEN no ' + Key + ' : a dry run WARNs', Mt(D, 'doc: WARN -- .*did not finish'), D);
    D:= Run(['document', '--unit', ODir + '\uO.pas', '--apply', '--no-backup', '--db', ODb]);
    Chk('OPEN no ' + Key + ' : --apply is refused, nothing written', (FCode = 1) and Mt(D, 'doc: REFUSED') and SameStr(Text('open\uO.pas'), Before),
      'exit=' + IntToStr(FCode) + ' ' + D);
    FFx.Put('open\uO.pas', Before);
    SetMeta(ODb, Key, Keep);
  end;
  // review 2, items 3 / 4: every command that can finish the run is named; a run in progress is not called dead
  var KDb: string:= FFx.P('killed.sqlite');
  Run(['index', ODir + '\uO.pas', '--db', KDb]);
  SetMeta(KDb, 'indexer_fingerprint', '-');
  var D: string:= Run(['document', '--unit', ODir + '\uO.pas', '--apply', '--no-backup', '--db', KDb]);
  Chk('OPEN a killed ad-hoc first run: the refusal names --project, a folder and --rebuild',
    (FCode = 1) and Mt(D, 'index --project') and Mt(D, 'index <folder>') and Mt(D, '--rebuild'), D);
  Chk('OPEN it says is running or did not finish', Mt(D, 'is running or did not finish'), D);
  var O: string:= Run(['index', ODir + '\uO.pas', '--db', KDb]);
  Chk('OPEN one file does not promise that a plain index records the build', not Mt(O, 'the next plain index records it'), O);
  Run(['index', ODir + '\uO.pas', '--rebuild', '--db', KDb]);
  D:= Run(['document', '--unit', ODir + '\uO.pas', '--db', KDb]);
  Chk('OPEN control: index <file> --rebuild finishes it', (FCode = 0) and not Mt(D, 'did not finish'), D);
  Run(['index', ODir, '--db', ODb]);
  D:= Run(['document', '--unit', ODir + '\uO.pas', '--apply', '--no-backup', '--db', ODb]);
  Chk('OPEN control: a finished index is documented, no WARN', (FCode = 0) and not Mt(D, 'did not finish') and not SameStr(Text('open\uO.pas'), Before), D);
end;

procedure TDLT2i1AutodocFixTest.TripleDocnameSection;
begin
  // TRIPLE (M3)
  var TDir: string:= FFx.P('triple');
  var TDb: string:= FFx.P('triple.sqlite');
  FFx.Put('triple\uT.pas', UT_PAS);
  Run(['index', TDir, '--db', TDb]);
  var G: string:= Run(['lint-all', '--db', TDb, '--rule', 'unused-global', '--quiet']);
  for var X: string in ['CAfterParen', 'CAfterBrace', 'CInTriple'] do
    Chk('TRIPLE ' + X + ' is named after/in a multi-line string: silent', not Mt(G, 'const ' + X + ' \('), G);
  Chk('TRIPLE control: CDead (a comment after the strings only) is reported', Mt(G, 'const CDead \('), G);

  // DOCNAME: a public routine nothing calls, named in another unit's managed doc block, is unused for BOTH rules; a called one is not
  var NDir: string:= FFx.P('docname');
  var NDb: string:= FFx.P('docname.sqlite');
  FFx.Put('docname\uN1.pas', UN1_PAS);
  FFx.Put('docname\uN2.pas', UN2_PAS);
  Run(['index', NDir, '--db', NDb]);
  G:= Run(['lint-all', '--db', NDb, '--rule', 'unused-public-symbol', '--quiet']);
  Chk('DOCNAME unused-public-symbol: FromLMT (only doc comments name it) is reported', Mt(G, 'FromLMT'), G);
  Chk('DOCNAME control: unused-public-symbol: Used (called) is silent', not Mt(G, '\bUsed\b is not'), G);
  G:= Run(['lint-all', '--db', NDb, '--rule', 'unused-global', '--quiet']);
  Chk('DOCNAME unused-global: CDocNamed (only doc comments name it) is reported', Mt(G, 'const CDocNamed \('), G);
end;

procedure TDLT2i1AutodocFixTest.SlashGuardGapSection;
begin
  // SLASH (M5)
  var SDir: string:= FFx.P('slash');
  var SDb: string:= FFx.P('slash.sqlite');
  FFx.Put('slash\uS.pas', US_PAS);
  Run(['index', SDir, '--db', SDb]);
  Run(['document', '--unit', SDir + '\uS.pas', '--apply', '--no-backup', '--db', SDb]);
  var T: string:= Text('slash\uS.pas');
  Chk('SLASH a slashes-only summary is dropped, facts stay', not Mt(T, '<summary>/') and Mt(T, '(?s)interface.*<remarks>.*procedure Hurt;'), T);
  Chk('SLASH control: a human summary holding slashes stays', T.Contains('<summary>Reads a //server/share path or a/b.</summary>'), T);

  // GUARD (M6)
  var GDir: string:= FFx.P('guard');
  var GDb: string:= FFx.P('guard.sqlite');
  FFx.Put('guard\uG.pas', 'unit uG;'#10#10'interface'#10#10 + Bar(GUARD_BANNER_LEN) + #10#10'procedure Work;'#10'procedure Caller;'#10#10'implementation'#10#10'procedure Work;'#10'begin'#10'  Writeln(''x'');'#10'end;'#10#10 +
    'procedure Caller;'#10'begin'#10'  Work;'#10'end;'#10#10'end.'#10);
  Run(['index', GDir, '--db', GDb]);
  var Before: string:= Text('guard\uG.pas');
  var D: string;
  SetEnvironmentVariable('DRAGLINT_DOC_SELFTEST_DAMAGE', 'banner');
  try
    D:= Run(['document', '--unit', GDir + '\uG.pas', '--apply', '--no-backup', '--db', GDb]);
  finally
    SetEnvironmentVariable('DRAGLINT_DOC_SELFTEST_DAMAGE', nil);
  end;
  Chk('GUARD a write that deletes a banner is refused, the file restored', (FCode <> 0) and Mt(D, 'doc apply REFUSED') and SameStr(Text('guard\uG.pas'), Before),
    'exit=' + IntToStr(FCode) + ' ' + D);
  FFx.Put('guard\uG.pas', Before);
  Run(['index', GDir, '--db', GDb]);
  D:= Run(['document', '--unit', GDir + '\uG.pas', '--apply', '--no-backup', '--db', GDb]);
  Chk('GUARD control: the same write without the damage passes', (FCode = 0) and Mt(D, 'documented, \d+ edit') and Text('guard\uG.pas').Contains(Bar(GUARD_BANNER_LEN) + #10), D);

  // GAP / STRIP
  var BDir: string:= FFx.P('gap');
  var BDb: string:= FFx.P('gap.sqlite');
  var B: string:= Bar(GAP_BANNER_LEN);
  var Sp: string:= BDir + '\uG2.pas';
  FFx.Put('gap\uG2.pas', 'unit uG2;'#10#10'interface'#10#10'/// <summary>Documented above a banner.</summary>'#10 + B + #10#10'procedure Gap;'#10#10'/// <summary>Plain one.</summary>'#10 +
    'procedure Plain;'#10#10'implementation'#10#10'procedure Gap;'#10'begin'#10'  Plain;'#10'end;'#10#10'procedure Plain;'#10'begin'#10'  Gap;'#10'end;'#10#10'end.'#10);
  Run(['index', BDir, '--db', BDb]);
  Run(['document', '--unit', Sp, '--apply', '--no-backup', '--db', BDb]);
  T:= Text('gap\uG2.pas');
  var Head: string:= T.Substring(0, T.IndexOf('procedure Gap;'));
  Chk('GAP doc + banner + blank + decl: one block, the summary kept, the facts in it',
    Mt(Head, '(?s)<summary>Documented above a banner\.</summary>\n/// <remarks>.*</remarks>\n' + B + '\n\n$'), Head);
  Run(['index', BDir, '--db', BDb]);
  D:= Run(['document', '--unit', Sp, '--db', BDb]);
  Chk('GAP pass 2 is a no-op', Mt(D, 'nothing to document'), D);
  D:= Run(['document', '--qname', 'uG2.Gap', '--strip', '--apply', '--no-backup', '--db', BDb]);
  T:= Text('gap\uG2.pas');
  Head:= T.Substring(0, T.IndexOf('procedure Gap;'));
  Chk('STRIP --qname removes what apply wrote above a banner', Mt(Head, 'interface\n\n/// <summary>Documented above a banner\.</summary>\n' + B + '\n\n$'), D + ' || ' + Head);
  var S2: string:= FFx.P('strip2');
  var S2Db: string:= FFx.P('strip2.sqlite');
  FFx.Put('strip2\uS2.pas', 'unit uS2;'#10#10'interface'#10#10'/// <remarks>'#10 + MK + 'BEGIN -->'#10'/// <para>Calls: SomethingElse</para>'#10 +
    MK + 'END -->'#10'/// </remarks>'#10 + B + #10'/// <summary>Own.</summary>'#10'/// <remarks>'#10 + MK + 'BEGIN -->'#10 +
    '/// <para>Calls: Mine</para>'#10 + MK + 'END -->'#10'/// </remarks>'#10'procedure Own;'#10#10'implementation'#10#10'procedure Own;'#10'begin'#10'end;'#10#10'end.'#10);
  Run(['index', S2, '--db', S2Db]);
  D:= Run(['document', '--qname', 'uS2.Own', '--strip', '--apply', '--no-backup', '--db', S2Db]);
  T:= Text('strip2\uS2.pas');
  Chk('STRIP --qname takes its own facts', Mt(T, '<summary>Own\.</summary>\nprocedure Own;'), D + ' || ' + T);
  Chk('STRIP --qname leaves the block above the banner', T.Contains('Calls: SomethingElse'), T);
end;

procedure TDLT2i1AutodocFixTest.TamperSection;
begin
  var MDir: string:= FFx.P('tam');
  var MDb: string:= FFx.P('tam.sqlite');
  FFx.Put('tam\uM.pas', UM_PAS);
  Run(['index', MDir, '--db', MDb]);
  var D: string:= Run(['document', '--unit', MDir + '\uM.pas', '--db', MDb]);
  Chk('TAMPER comments between an attribute and its heading are not tampering', not Mt(D, 'look unchanged by timestamp'), D);
  D:= Run(['document', '--unit', MDir + '\uM.pas', '--apply', '--no-backup', '--db', MDb]);
  var T: string:= Text('tam\uM.pas');
  for var X: string in ['InlineBrace', 'StarLine', 'TwoLines', 'StarTwo'] do
    Chk('TAMPER ' + X + ' (decorated, commented) is documented above its attribute', Mt(T, '</remarks>\n    \[Mark\][^;]*procedure ' + X + ';'), D + ' || ' + T);
  Chk('TAMPER no edit was refused', not Mt(D, 'REFUSED'), D);
end;

procedure TDLT2i1AutodocFixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2iautodoc');
  StampSection;
  RescanKeepMainSection;
  BuildSection;
  OpenSection;
  TripleDocnameSection;
  SlashGuardGapSection;
  TamperSection;
end;

procedure TDLT2i1AutodocFixTest.TearDownFixture;
begin
  FreeAndNil(FFx);
  FreeAndNil(FRec);
end;

procedure TDLT2i1AutodocFixTest.A1AutodocFixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('A1AutodocFixCheck', [
    'STAMP control: the project index is Win64 Debug', 'STAMP control: --project sees OnlyDebug', 'STAMP control: --project sees OnlyWin64',
    'STAMP control: --project sees OnlyInc', 'STAMP control: --project sees OnlyLevel', 'STAMP control: the tamper is seen',
    'STAMP a rescan after a define change leaves the DB fingerprint', 'STAMP the next index --project re-parses the stale files',
    'STAMP an older extractor: the one file is parsed', 'STAMP an older extractor: the DB fingerprint stays the older one',
    'STAMP an older extractor: index --project then finishes and stamps', 'STAMP one file does not close an interrupted --rebuild',
    'RESCAN control --unit : the tamper is seen and its rescan fails', 'RESCAN --unit --apply is refused, nothing written',
    'RESCAN control --qname : the tamper is seen and its rescan fails', 'RESCAN --qname --apply is refused, nothing written',
    'RESCAN control --project : the tamper is seen and its rescan fails', 'RESCAN --project --apply is refused, nothing written',
    'RESCAN control document-all : the tamper is seen and its rescan fails', 'RESCAN document-all --apply is refused, nothing written',
    'RESCAN a dry run WARNs and goes on', 'RESCAN control: after index --project the same --apply writes',
    'KEEP control: the DB is Win32 Release', 'KEEP document --project --reindex keeps platform and config', 'KEEP and parses as Win32 Release',
    'MAIN control: indexed as Win64 Debug', 'MAIN one file is taken with the project build', 'MAIN control: no .dproj on disk is still refused',
    'BUILD plain index <file>: parsed, exit 0', 'BUILD plain index <file> keeps the project fingerprint',
    'BUILD plain index <file> still sees OnlyDebug', 'BUILD plain index <file> still sees OnlyWin64',
    'CTX plain index <file> still sees OnlyInc', 'CTX plain index <file> still sees OnlyLevel', 'CTX and not the other branch',
    'BUILD a DB copy outside _D-RAG keeps the fingerprint too', 'BUILD the copy still sees OnlyDebug', 'BUILD the copy still sees OnlyWin64',
    'BUILD the copy still sees OnlyInc', 'BUILD the copy still sees OnlyLevel',
    'BUILD no project file left: refused, naming index --project', 'BUILD refused: the rows stay', 'BUILD control: --platform Win32 stamped win32',
    'BUILD control: the tamper is seen (Win32 DB)', 'BUILD a doc rescan keeps the Win32 stamp of a Win64-marked project', 'BUILD and parses as Win32',
    'BUILD an explicit other platform into a project DB is refused', 'BUILD control: a folder DB still takes one file',
    'BUILD one file keeps the platform of a folder DB', 'BUILD an explicit other platform: taken for the file, the folder DB is not stamped Win32',
    'BUILD the next folder run re-parses just that file', 'BUILD control: an ad-hoc DB is stamped and takes a second file',
    'OPEN no resolver_fingerprint : a dry run WARNs', 'OPEN no resolver_fingerprint : --apply is refused, nothing written',
    'OPEN no indexer_fingerprint : a dry run WARNs', 'OPEN no indexer_fingerprint : --apply is refused, nothing written',
    'OPEN a killed ad-hoc first run: the refusal names --project, a folder and --rebuild', 'OPEN it says is running or did not finish',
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
    'TAMPER comments between an attribute and its heading are not tampering',
    'TAMPER InlineBrace (decorated, commented) is documented above its attribute', 'TAMPER StarLine (decorated, commented) is documented above its attribute',
    'TAMPER TwoLines (decorated, commented) is documented above its attribute', 'TAMPER StarTwo (decorated, commented) is documented above its attribute',
    'TAMPER no edit was refused']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT2i1AutodocFixTest);

end.
