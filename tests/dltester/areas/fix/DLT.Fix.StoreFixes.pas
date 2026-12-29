unit DLT.Fix.StoreFixes;

/// <summary>Store-backed fixers (unused-private-member, discarded-effect-free-result, unused-public-symbol,
/// unused-unit-in-uses, classname-string-compare, empty-procedure-body, property-accessor-name): the NEGATIVE shapes
/// they must decline (overloads, stale index, a call in a then-branch, metaclass, no --db) and the positive ones that
/// must equal their .fixed.pas, each with its positive control.</summary>
/// <remarks>Twin of tests\autofix\run_store_fixes.ps1 (34 checks -> 34 tests, same expectations, same scenario order:
/// every scenario runs once in SetupFixture, each test asserts the outcome of one runner check). Category fix.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_store_fixes.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixStoreFixesTest = class
  strict private
    FWork: string;
    FOk: TDictionary<string, Boolean>;
    FWhy: TDictionary<string, string>;
    procedure Rec(const pKey, pDetail: string; pOk: Boolean);
    procedure ScenarioOverload;
    procedure ScenarioStale;
    procedure ScenarioThen;
    procedure ScenarioPure;
    procedure ScenarioPub;
    procedure ScenarioUses;
    procedure ScenarioClassName;
    procedure ScenarioEmpty;
    procedure ScenarioAccessor;
  public
    /// <summary>Runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the results and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner check.</summary>
    /// <param name="pKey">Check key recorded by the scenario.</param>
    [Test]
    [TestCase('overload: rule fires', 'overload.fires')]
    [TestCase('overload: file unchanged', 'overload.same')]
    [TestCase('stale: first run deleted FDead', 'stale.first')]
    [TestCase('stale: second run kept FLive', 'stale.second')]
    [TestCase('then: rule fires', 'then.fires')]
    [TestCase('then: file unchanged', 'then.same')]
    [TestCase('pure: rule fires', 'pure.fires')]
    [TestCase('pure: matches upure.fixed.pas', 'pure.fixed')]
    [TestCase('pure: no longer fires after reindex', 'pure.gone')]
    [TestCase('pub: own-unit tier fires for Twice', 'pub.fires')]
    [TestCase('pub: matches upub.fixed.pas', 'pub.fixed')]
    [TestCase('pub: Twice no longer reported', 'pub.gone')]
    [TestCase('pub: second run changes nothing', 'pub.second')]
    [TestCase('pubearly: own-unit tier fires', 'pubearly.fires')]
    [TestCase('pubearly: file unchanged', 'pubearly.same')]
    [TestCase('uses: ubhelp reported', 'uses.ubhelp')]
    [TestCase('uses: leading-comma entries reported', 'uses.leading')]
    [TestCase('uses: uihelp reported with caveat', 'uses.uihelp')]
    [TestCase('uses: matches uuses.fixed.pas', 'uses.fixed')]
    [TestCase('uses: uusesl1 matches fixed', 'uses.l1')]
    [TestCase('uses: uusesl2 matches fixed', 'uses.l2')]
    [TestCase('uses: only uihelp still reported', 'uses.only')]
    [TestCase('usesstale: second run changed nothing', 'usesstale.second')]
    [TestCase('clsnodb: rule fires', 'clsnodb.fires')]
    [TestCase('clsnodb: file unchanged without --db', 'clsnodb.same')]
    [TestCase('clsmeta: rule fires twice', 'clsmeta.fires')]
    [TestCase('clsmeta: file unchanged', 'clsmeta.same')]
    [TestCase('emptylive: rule fires twice', 'emptylive.fires')]
    [TestCase('emptylive: file unchanged', 'emptylive.same')]
    [TestCase('emptystale: first run deleted Lonely only', 'emptystale.first')]
    [TestCase('emptystale: second run kept Other', 'emptystale.second')]
    [TestCase('accstale: rule fires', 'accstale.fires')]
    [TestCase('accstale: file unchanged on shifted index', 'accstale.same')]
    [TestCase('emptynodb: file unchanged without --db', 'emptynodb.same')]
    procedure Check(const pKey: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common,
  DLT.FX;

const
  STORE = 'tests\autofix\store-fixes\';
  NO_GATE = '--no-compile-gate';
  NO_BACKUP = '--no-backup';

type
  /// <summary>One scratch case: its file, its index and, for copied cases, its fixture folder.</summary>
  TStoreCase = record
    Dir: string;
    FileName: string;
    Db: string;
    Src: string;
  end;

function NewCase(const pWork, pName: string; const pLines: array of string): TStoreCase;
begin
  Result.Dir:= TPath.Combine(pWork, pName);
  TDirectory.CreateDirectory(Result.Dir);
  Result.FileName:= TPath.Combine(Result.Dir, 'u' + pName + '.pas');
  var Text: string:= '';
  for var L: string in pLines do
    Text:= Text + L + #13#10;
  TDLWorkDir.WriteAsciiCrlf(Result.FileName, Text);
  Result.Db:= TPath.Combine(Result.Dir, '_case.sqlite');
  Result.Src:= '';
  TFX.Index(Result.Dir, Result.Db, Result.Dir);
end;

function CopyCase(const pWork, pName, pId: string): TStoreCase;
begin
  Result.Dir:= TPath.Combine(pWork, pName);
  TDirectory.CreateDirectory(Result.Dir);
  Result.Src:= TFX.Fixture(STORE + pId);
  Result.FileName:= '';
  for var F: string in TDirectory.GetFiles(Result.Src, '*.pas') do
    if not TPath.GetFileName(F).EndsWith('.fixed.pas') then
      TDLWorkDir.CopyInto(F, Result.Dir);
  Result.Db:= TPath.Combine(Result.Dir, '_case.sqlite');
  TFX.Index(Result.Dir, Result.Db, Result.Dir);
end;

procedure Reindex(const pCase: TStoreCase);
begin
  TFX.Index(pCase.Dir, pCase.Db, pCase.Dir);
end;

procedure FixOnce(const pCase: TStoreCase; const pRule: string; const pExtra: TArray<string>);
begin
  TDLEngine.Run(TFix.Args(['lint', '--file', pCase.FileName, '--db', pCase.Db, '--fix', '--fix-rule', pRule, '--apply',
    NO_GATE, NO_BACKUP], pExtra), pCase.Dir);
end;

procedure FixAll(const pCase: TStoreCase; const pRule: string; const pExtra: TArray<string>);
begin
  TDLEngine.Run(TFix.Args(['lint-all', '--db', pCase.Db, '--fix', '--fix-rule', pRule, '--apply', NO_GATE, NO_BACKUP],
    pExtra), pCase.Dir);
end;

function Fires(const pCase: TStoreCase; const pRule: string; const pExtra: TArray<string>): Integer;
begin
  var Rows: TFixRows:= TFix.Rows(TDLEngine.Run(TFix.Args(['lint', '--file', pCase.FileName, '--db', pCase.Db, '--rule',
    pRule, '--json'], pExtra), pCase.Dir).StdOut);
  Result:= (if Rows.Parsed then Rows.CountOf(pRule) else -1);
end;

function AllRows(const pCase: TStoreCase; const pRule, pFileName, pNeedle: string): Integer;
begin
  var Rows: TFixRows:= TFix.Rows(TDLEngine.Run(['lint-all', '--db', pCase.Db, '--rule', pRule, '--json'],
    pCase.Dir).StdOut);
  if not Rows.Parsed then
    Exit(-1);
  Result:= 0;
  for var R: TFixRow in Rows.Items do
    if (R.Rule = pRule) and (TPath.GetFileName(R.FileName) = pFileName) and R.Message.Contains(pNeedle) then  // dl:ok filename-compare-case@9b04 -- REVIEWED 2026-12-03 DTEST1b: both names come from the same Windows API on one scratch tree
      Inc(Result);
end;

function SameAsFixed(const pCase: TStoreCase; const pName: string): Boolean;
begin
  Result:= TFile.ReadAllText(TPath.Combine(pCase.Dir, pName + '.pas')) =
    TFile.ReadAllText(TPath.Combine(pCase.Src, pName + '.fixed.pas'));
end;

procedure TDLFixStoreFixesTest.Rec(const pKey, pDetail: string; pOk: Boolean);
begin
  FOk.AddOrSetValue(pKey, pOk);
  FWhy.AddOrSetValue(pKey, pDetail);
end;

procedure TDLFixStoreFixesTest.ScenarioOverload;
begin
  var C: TStoreCase:= NewCase(FWork, 'overload', ['unit uoverload;', '', 'interface', '', 'type', '  TBox = class', '  private',
    '    procedure Dead(A: Integer); overload;', '    procedure Dead(const S: string); overload;', '  public',
    '    procedure Run;', '  end;', '', 'implementation', '', 'procedure TBox.Dead(A: Integer);', 'begin', 'end;', '',
    'procedure TBox.Dead(const S: string);', 'begin', 'end;', '', 'procedure TBox.Run;', 'begin', 'end;', '', 'end.']);
  var Before: string:= TFile.ReadAllText(C.FileName);
  Rec('overload.fires', 'unused-private-member fires on the overloads', Fires(C, 'unused-private-member', nil) >= 1);
  FixOnce(C, 'unused-private-member', nil);
  Rec('overload.same', 'overloads must not be deleted', TFile.ReadAllText(C.FileName) = Before);
end;

procedure TDLFixStoreFixesTest.ScenarioStale;
begin
  var C: TStoreCase:= NewCase(FWork, 'stale', ['unit ustale;', '', 'interface', '', 'type', '  TBox = class', '  private',
    '    FDead: Integer;', '    FLive: Integer;', '  public', '    procedure Run;', '  end;', '', 'implementation', '',
    'procedure TBox.Run;', 'begin', '  FLive:= 1;', 'end;', '', 'end.']);
  FixOnce(C, 'unused-private-member', nil);
  var After1: string:= TFile.ReadAllText(C.FileName);
  Rec('stale.first', 'first run deletes FDead only', (not After1.Contains('FDead')) and After1.Contains('FLive: Integer;'));
  FixOnce(C, 'unused-private-member', nil);
  Rec('stale.second', 'second run on the stale index must keep FLive', TFile.ReadAllText(C.FileName) = After1);
end;

procedure TDLFixStoreFixesTest.ScenarioThen;
begin
  var Cfg: string:= TPath.Combine(FWork, 'pure.config.json');
  TFile.WriteAllText(Cfg, '{"enabled":["discarded-effect-free-result"]}');
  var C: TStoreCase:= NewCase(FWork, 'then', ['unit uthen;', '', 'interface', '', 'function Twice(A: Integer): Integer;',
    'procedure Run(X: Integer);', '', 'implementation', '', 'function Twice(A: Integer): Integer;', 'begin',
    '  Result:= A * 2;', 'end;', '', 'procedure Run(X: Integer);', 'begin', '  if X > 0 then', '    Twice(5);',
    '  Writeln(X);', 'end;', '', 'end.']);
  var Before: string:= TFile.ReadAllText(C.FileName);
  Rec('then.fires', 'discarded-effect-free-result fires', Fires(C, 'discarded-effect-free-result', ['--config', Cfg]) >= 1);
  FixAll(C, 'discarded-effect-free-result', ['--config', Cfg]);
  Rec('then.same', 'a call in a then-branch must stay', TFile.ReadAllText(C.FileName) = Before);
end;

procedure TDLFixStoreFixesTest.ScenarioPure;
begin
  var Cfg: string:= TPath.Combine(FWork, 'pure.config.json');
  var Src: string:= TFX.Fixture(STORE + 'discarded-effect-free-result');
  var C: TStoreCase:= NewCase(FWork, 'pure', ['unit upure;']);
  TFile.Copy(TPath.Combine(Src, 'upure.pas'), C.FileName, True);
  TFX.Index(C.Dir, C.Db, C.Dir);
  Rec('pure.fires', 'rule fires on upure', Fires(C, 'discarded-effect-free-result', ['--config', Cfg]) >= 1);
  FixAll(C, 'discarded-effect-free-result', ['--config', Cfg]);
  Rec('pure.fixed', 'result differs from upure.fixed.pas',
    TFile.ReadAllText(C.FileName) = TFile.ReadAllText(TPath.Combine(Src, 'upure.fixed.pas')));
  Reindex(C);
  Rec('pure.gone', 'rule still fires after the reindex', Fires(C, 'discarded-effect-free-result', ['--config', Cfg]) = 0);
end;

procedure TDLFixStoreFixesTest.ScenarioPub;
begin
  var C: TStoreCase:= CopyCase(FWork, 'pub', 'unused-public-symbol');
  Rec('pub.fires', 'own-unit tier fires for Twice',
    AllRows(C, 'unused-public-symbol', 'upub.pas', 'Twice is only referenced within its own unit') = 1);
  FixAll(C, 'unused-public-symbol', nil);
  Rec('pub.fixed', 'result differs from upub.fixed.pas', SameAsFixed(C, 'upub'));
  Reindex(C);
  Rec('pub.gone', 'Twice still reported after the reindex', AllRows(C, 'unused-public-symbol', 'upub.pas', 'Twice') = 0);
  var Before: string:= TFile.ReadAllText(TPath.Combine(C.Dir, 'upub.pas'));
  FixAll(C, 'unused-public-symbol', nil);
  Rec('pub.second', 'a second run changed the file', TFile.ReadAllText(TPath.Combine(C.Dir, 'upub.pas')) = Before);
  var E: TStoreCase:= NewCase(FWork, 'pubearly', ['unit upubearly;', '', 'interface', '', 'function Twice(A: Integer): Integer;',
    'procedure Run;', '', 'implementation', '', 'procedure Run;', 'begin', '  Writeln(Twice(2));', 'end;', '',
    'function Twice(A: Integer): Integer;', 'begin', '  Result:= A * 2;', 'end;', '', 'end.']);
  var EBefore: string:= TFile.ReadAllText(E.FileName);
  Rec('pubearly.fires', 'own-unit tier fires',
    AllRows(E, 'unused-public-symbol', 'upubearly.pas', 'Twice is only referenced within its own unit') = 1);
  FixAll(E, 'unused-public-symbol', nil);
  Rec('pubearly.same', 'the call precedes the body: file must stay', TFile.ReadAllText(E.FileName) = EBefore);
end;

procedure TDLFixStoreFixesTest.ScenarioUses;
begin
  var C: TStoreCase:= CopyCase(FWork, 'uses', 'unused-unit-in-uses');
  Rec('uses.ubhelp', 'ubhelp reported', AllRows(C, 'unused-unit-in-uses', 'uuses.pas', '''ubhelp''') = 1);
  Rec('uses.leading', 'leading-comma entries reported (2 + 2)',
    (AllRows(C, 'unused-unit-in-uses', 'uusesl1.pas', '''') = 2) and (AllRows(C, 'unused-unit-in-uses', 'uusesl2.pas', '''') = 2));
  Rec('uses.uihelp', 'uihelp reported with its initialization caveat',
    AllRows(C, 'unused-unit-in-uses', 'uuses.pas', '''uihelp''') = 1);
  FixAll(C, 'unused-unit-in-uses', nil);
  Rec('uses.fixed', 'uuses differs from uuses.fixed.pas', SameAsFixed(C, 'uuses'));
  Rec('uses.l1', 'uusesl1 differs from its fixed file', SameAsFixed(C, 'uusesl1'));
  Rec('uses.l2', 'uusesl2 differs from its fixed file', SameAsFixed(C, 'uusesl2'));
  Reindex(C);
  Rec('uses.only', 'after the reindex only uihelp must be reported',
    (AllRows(C, 'unused-unit-in-uses', 'uuses.pas', '''') = 1) and (AllRows(C, 'unused-unit-in-uses', 'uuses.pas', '''uihelp''') = 1));
  var S: TStoreCase:= CopyCase(FWork, 'usesstale', 'unused-unit-in-uses');
  FixAll(S, 'unused-unit-in-uses', nil);
  var After1: string:= TFile.ReadAllText(TPath.Combine(S.Dir, 'uuses.pas'));
  FixAll(S, 'unused-unit-in-uses', nil);
  Rec('usesstale.second', 'second run on the stale index changed the file',
    TFile.ReadAllText(TPath.Combine(S.Dir, 'uuses.pas')) = After1);
end;

procedure TDLFixStoreFixesTest.ScenarioClassName;
begin
  var N: TStoreCase:= NewCase(FWork, 'clsnodb', ['unit uclsnodb;', '', 'interface', '', 'type', '  TBox = class',
    '    function Kind(X: TObject): Integer;', '  end;', '', 'implementation', '', 'function TBox.Kind(X: TObject): Integer;',
    'begin', '  Result:= 0;', '  if X.ClassName = ''TBox'' then Result:= 1;', 'end;', '', 'end.']);
  var NBefore: string:= TFile.ReadAllText(N.FileName);
  TDLEngine.Run(['lint', '--file', N.FileName, '--fix', '--fix-rule', 'classname-string-compare', '--apply', '--no-compile-gate', NO_BACKUP],
    N.Dir);
  Rec('clsnodb.fires', 'classname-string-compare fires', Fires(N, 'classname-string-compare', nil) >= 1);
  Rec('clsnodb.same', 'without --db the file must stay', TFile.ReadAllText(N.FileName) = NBefore);
  var M: TStoreCase:= NewCase(FWork, 'clsmeta', ['unit uclsmeta;', '', 'interface', '', 'type', '  TBox = class',
    '    class function IsBox: Boolean;', '    function IsForm(X: TObject): Boolean;', '  end;', '', 'implementation', '',
    'class function TBox.IsBox: Boolean;', 'begin', '  Result:= Self.ClassName = ''TBox'';', 'end;', '',
    'function TBox.IsForm(X: TObject): Boolean;', 'begin', '  Result:= X.ClassName = ''TNoSuchForm'';', 'end;', '', 'end.']);
  var MBefore: string:= TFile.ReadAllText(M.FileName);
  Rec('clsmeta.fires', 'rule fires twice', Fires(M, 'classname-string-compare', nil) = 2);
  FixOnce(M, 'classname-string-compare', nil);
  Rec('clsmeta.same', 'metaclass compares must stay', TFile.ReadAllText(M.FileName) = MBefore);
end;

procedure TDLFixStoreFixesTest.ScenarioEmpty;  // dl:ok duplicate-code@b9e3 -- REVIEWED 2026-12-03 DTEST1b: scaffolding repeated per twin on purpose; each twin stays standalone like its old runner
begin
  var L: TStoreCase:= NewCase(FWork, 'emptylive', ['unit uemptylive;', '', 'interface', '', 'type', '  TBox = class',
    '  public', '    procedure AfterConstruction; override;', '    procedure Hook;', '    procedure Tail;', '    procedure Run;', '  end;', '',
    'implementation', '', 'procedure TBox.AfterConstruction;', 'begin', 'end;', '', 'procedure TBox.Hook;', 'begin', 'end;',
    '', 'procedure TBox.Tail;', 'begin', 'end;', '', 'procedure TBox.Run;', 'begin', '  Hook;', '  Tail;', 'end;', '', 'end.']);
  var LBefore: string:= TFile.ReadAllText(L.FileName);
  { 2.8: the override is no finding any more; the two called bodies are }
  Rec('emptylive.fires', 'rule fires twice', Fires(L, 'empty-procedure-body', nil) = 2);
  FixOnce(L, 'empty-procedure-body', nil);
  Rec('emptylive.same', 'override and called empty bodies must stay', TFile.ReadAllText(L.FileName) = LBefore);
  var S: TStoreCase:= NewCase(FWork, 'emptystale', ['unit uemptystale;', '', 'interface', '', 'procedure Run;', '',  // dl:ok duplicate-code@8957 -- REVIEWED 2026-12-03 DTEST1b: scaffolding repeated per twin on purpose; each twin stays standalone like its old runner
    'implementation', '', 'procedure Lonely;', 'begin', 'end;', '', 'procedure Other;', 'begin', 'end;', '', 'procedure Run;',
    'begin', '  Other;', 'end;', '', 'end.']);
  FixOnce(S, 'empty-procedure-body', nil);
  var After1: string:= TFile.ReadAllText(S.FileName);
  Rec('emptystale.first', 'first run deletes Lonely only', (not After1.Contains('Lonely')) and After1.Contains('procedure Other;'));
  FixOnce(S, 'empty-procedure-body', nil);
  Rec('emptystale.second', 'second run on the stale index must keep Other', TFile.ReadAllText(S.FileName) = After1);
  var D: TStoreCase:= NewCase(FWork, 'emptynodb', ['unit uemptynodb;', '', 'interface', '', 'implementation', '',
    'procedure Lonely;', 'begin', 'end;', '', 'end.']);
  var DBefore: string:= TFile.ReadAllText(D.FileName);
  TDLEngine.Run(['lint', '--file', D.FileName, '--fix', '--fix-rule', 'empty-procedure-body', '--apply', NO_BACKUP], D.Dir);
  Rec('emptynodb.same', 'without --db the file must stay', TFile.ReadAllText(D.FileName) = DBefore);
end;

procedure TDLFixStoreFixesTest.ScenarioAccessor;
begin
  var C: TStoreCase:= NewCase(FWork, 'accstale', ['unit uaccstale;', '', 'interface', '', 'type', '  TBox = class',
    '  private', '    function Reader: Integer;', '  public', '    property Count: Integer read Reader;', '  end;', '',
    'implementation', '', 'function TBox.Reader: Integer;', 'begin', '  Result:= 1;', 'end;', '', 'end.']);
  var Cfg: string:= TPath.Combine(FWork, 'acc.config.json');
  TFile.WriteAllText(Cfg, '{"enabled":["property-accessor-name"],"autofix":["property-accessor-name"]}');
  Rec('accstale.fires', 'property-accessor-name fires', Fires(C, 'property-accessor-name', ['--config', Cfg]) >= 1);
  TDLWorkDir.WriteAsciiCrlf(C.FileName, '{ inserted after indexing }'#13#10 + TFile.ReadAllText(C.FileName));
  var Before: string:= TFile.ReadAllText(C.FileName);
  FixOnce(C, 'property-accessor-name', ['--config', Cfg]);
  Rec('accstale.same', 'the shifted index must not be applied', TFile.ReadAllText(C.FileName) = Before);
end;

procedure TDLFixStoreFixesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixstore');
  FOk:= TDictionary<string, Boolean>.Create;
  FWhy:= TDictionary<string, string>.Create;
  ScenarioOverload;
  ScenarioStale;
  ScenarioThen;
  ScenarioPure;
  ScenarioPub;
  ScenarioUses;
  ScenarioClassName;
  ScenarioEmpty;
  ScenarioAccessor;
end;

procedure TDLFixStoreFixesTest.TearDownFixture;
begin
  FOk.Free;
  FWhy.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixStoreFixesTest.Check(const pKey: string);
begin
  Assert.IsTrue(FOk.ContainsKey(pKey), 'the scenario recorded no result for ' + pKey);
  Assert.IsTrue(FOk[pKey], pKey + ': ' + FWhy[pKey]);  // dl:ok dictionary-get-without-check@a792 -- REVIEWED 2026-12-03 DTEST1b: key asserted present on the line before; a miss is a test failure
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixStoreFixesTest);

end.
