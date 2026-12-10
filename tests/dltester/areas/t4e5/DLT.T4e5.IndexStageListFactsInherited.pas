unit DLT.T4e5.IndexStageListFactsInherited;

/// <summary>Twin of run_index_stage_list_facts_inherited.ps1: B-24: every path that re-parses files into an index (index, index --rebuild, reconcile-project --db heal) runs the same link stages, facts-inherited included; one stage list in DRagLint.CLI.pas.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (one test per Check of the runner, ids in the runner's order). The fixture (ifXBase / ifChild / Q.dpr / Q.dproj) is written into three scratch folders; the heal path edits ifChild.pas and bumps its mtime +5 s as the runner does. The two source checks read src\cli\DRagLint.CLI.pas of the repo. Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_stage_list_facts_inherited.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5IndexStageListFactsInheritedTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1IndexStageListFactsInheritedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T4e5.Common;

const
  KEYS: array[0..8] of string = (
  'C1',
  'C2',
  'C3',
  'H1',
  'H2',
  'H3',
  'H4',
  'S1',
  'S2');
  CHECKS: array[0..8] of string = (
  'control: incremental index -> WriteInherited writes "FOwn, FBaseField"',
  'control: incremental index -> WriteAdded writes "FBaseField"',
  'rebuild -> same facts as incremental',
  'reconcile --db heal re-parsed the edited member (WriteAdded has a facts row)',
  'B-24 reconcile --db heal -> WriteInherited keeps inherited FBaseField',
  'B-24 reconcile --db heal -> WriteAdded writes inherited FBaseField',
  'B-24 a following incremental index agrees (nothing left stale)',
  'one stage list: Stage(..''facts-inherited''..) occurs once in DRagLint.CLI.pas',
  'one stage list: Stage(..''ancestry''..) occurs once in DRagLint.CLI.pas');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  CHILD_V1: array[0..14] of string = ('unit ifChild;', 'interface', 'uses ifXBase;', 'type', '  TChild = class(TPlainBase)', '  private', '    FOwn: Integer;',
    '  public', '    procedure WriteInherited;', '  end;', 'implementation', 'procedure TChild.WriteInherited;', 'begin', '  FOwn := 1;', '  FBaseField := 2;');

function ChildText(pV2: Boolean): string;  // dl:ok boolean-flag-parameter@b908 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  Result:= '';
  for var L: string in CHILD_V1 do
    Result:= Result + L + #10;
  Result:= Result + 'end;' + #10;
  if pV2 then
    Result:= Result.Replace('    procedure WriteInherited;' + #10, '    procedure WriteInherited;' + #10 + '    procedure WriteAdded;' + #10) +
      'procedure TChild.WriteAdded;' + #10 + 'begin' + #10 + '  FBaseField := 3;' + #10 + 'end;' + #10;
  Result:= Result + 'end.' + #10;
end;

procedure NewFixture(pFx: TC4Fx; const pDir: string);
begin
  pFx.Put(pDir + '\ifXBase.pas', TT5.L(['unit ifXBase;', 'interface', 'type', '  TPlainBase = class', '  protected', '    FBaseField: Integer;', '  end;', 'implementation', 'end.']));
  pFx.Put(pDir + '\ifChild.pas', ChildText(False));
  pFx.Put(pDir + '\Q.dpr', TT5.L(['program Q;', 'uses', '  ifXBase in ''ifXBase.pas'',', '  ifChild in ''ifChild.pas'';', 'begin', 'end.']));
  pFx.Put(pDir + '\Q.dproj', TT5.Dproj('Q.dpr', '', '<DCCReference Include="ifXBase.pas"/><DCCReference Include="ifChild.pas"/>'));
end;

procedure EditChild(pFx: TC4Fx; const pDir: string);
begin
  pFx.Put(pDir + '\ifChild.pas', ChildText(True));
  System.IOUtils.TFile.SetLastWriteTime(pFx.P(pDir + '\ifChild.pas'), Now + 5 / 86400);  // dl:ok magic-literal@6da3, large-magic-number@6da3 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
end;

function Writes(pFx: TC4Fx; const pDb, pQName: string): string;
begin
  var R: TTwinRows:= TT5.Sql(pFx, pDb, 'SELECT f.writes_fields FROM symbol_facts f JOIN symbols s ON s.id=f.symbol_id WHERE s.qualified_name=''' + pQName + '''');  // dl:ok sql-injection-concat@c031 -- REVIEWED 2026-12-08 DTEST4E-LINT: fixed fixture symbol name in a scratch DB query
  if Length(R.Cols) = 0 then
    Exit('<no-output>');
  if R.Count <> 1 then
    Exit('<rows=' + IntToStr(R.Count) + '>');
  Result:= R.Rows[0][0];
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5IndexStageListFactsInheritedTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5IndexStageListFactsInheritedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5stagelist');
  try
    NewFixture(Fx, 'B');
    var BDb: string:= Fx.P('B\b.sqlite');
    TT5.Both(Fx, ['index', '--project', Fx.P('B\Q.dproj'), '--db', BDb]);
    EditChild(Fx, 'B');
    TT5.Both(Fx, ['index', '--project', Fx.P('B\Q.dproj'), '--db', BDb]);
    var Wb: string:= Writes(Fx, BDb, 'ifChild.TChild.WriteInherited');
    var Ab: string:= Writes(Fx, BDb, 'ifChild.TChild.WriteAdded');
    Chk('C1', Wb = 'FOwn, FBaseField', 'got=' + Wb);
    Chk('C2', Ab = 'FBaseField', 'got=' + Ab);
    NewFixture(Fx, 'A');
    EditChild(Fx, 'A');
    var ADb: string:= Fx.P('A\a.sqlite');
    TT5.Both(Fx, ['index', '--project', Fx.P('A\Q.dproj'), '--db', ADb, '--rebuild']);
    var Wa: string:= Writes(Fx, ADb, 'ifChild.TChild.WriteInherited');
    Chk('C3', (Wa = Wb) and (Writes(Fx, ADb, 'ifChild.TChild.WriteAdded') = Ab), 'got=' + Wa);
    NewFixture(Fx, 'D');
    var DDb: string:= Fx.P('D\d.sqlite');
    TT5.Both(Fx, ['index', '--project', Fx.P('D\Q.dproj'), '--db', DDb]);
    EditChild(Fx, 'D');
    TT5.Both(Fx, ['reconcile-project', Fx.P('D\Q.dproj'), '--db', DDb]);
    var Ad: string:= Writes(Fx, DDb, 'ifChild.TChild.WriteAdded');
    Chk('H1', not Ad.StartsWith('<'), 'got=' + Ad);
    var Wd: string:= Writes(Fx, DDb, 'ifChild.TChild.WriteInherited');
    Chk('H2', Wd = 'FOwn, FBaseField', 'got=' + Wd);
    Chk('H3', Ad = 'FBaseField', 'got=' + Ad);
    TT5.Both(Fx, ['index', '--project', Fx.P('D\Q.dproj'), '--db', DDb]);
    Chk('H4', Writes(Fx, DDb, 'ifChild.TChild.WriteInherited') = 'FOwn, FBaseField');
    var Cli: string:= System.IOUtils.TFile.ReadAllText(TDLPaths.Repo('src\cli\DRagLint.CLI.pas'));
    var NFacts: Integer:= TRegEx.Matches(Cli, 'Stage\([^;]*''facts-inherited''').Count;
    var NAnc: Integer:= TRegEx.Matches(Cli, 'Stage\([^;]*''ancestry''').Count;
    Chk('S1', NFacts = 1, 'n=' + IntToStr(NFacts));
    Chk('S2', NAnc = 1, 'n=' + IntToStr(NAnc));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5IndexStageListFactsInheritedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5IndexStageListFactsInheritedTest.T1IndexStageListFactsInheritedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1IndexStageListFactsInheritedCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5IndexStageListFactsInheritedTest);

end.
