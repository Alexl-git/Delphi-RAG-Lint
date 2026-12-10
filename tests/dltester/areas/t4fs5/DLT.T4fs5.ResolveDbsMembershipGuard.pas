unit DLT.T4fs5.ResolveDbsMembershipGuard;

/// <summary>Twin of run_resolve_dbs_membership_guard.ps1: `resolve-dbs --in file` answers from what the indexes CONTAIN, not from where the project file sits -- a unit in a sibling folder is resolved to BOTH project indexes holding it (holders lead, the folder-wide index stays as a trailing fallback, the active project breaks the tie), a file no index contains still falls back to the folder rule, and a unit in the project's own folder still resolves.</summary>
/// <remarks>Same 10 checks as the runner (1:1). Spawned CLI calls on a scratch fixture tree (root\shared, app, app2, loose) indexed file by file into three scratch DBs and a scratch manifest passed with --config; the runner was listed lsp/serve-blocked by a keyword match only. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolve_dbs_membership_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5ResolveDbsMembershipGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ResolveDbsMembershipCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

function UnitText(const pName, pBody: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10#10 + pBody;
end;

/// <summary>The non-blank stdout lines of `resolve-dbs --in pFile --config pCfg [--project pProj]`.</summary>
function ResolveIn(pFx: TC4Fx; const pCfg, pFile, pProj: string): TArray<string>;
begin
  var R: string;
  if pProj = '' then
    R:= TT3.Go(pFx, ['resolve-dbs', '--in', pFile, '--config', pCfg]).StdOut
  else
    R:= TT3.Go(pFx, ['resolve-dbs', '--in', pFile, '--config', pCfg, '--project', pProj]).StdOut;
  Result:= nil;
  for var L: string in R.Replace(#13#10, #10).Split([#10]) do
    if L.Trim <> '' then
      Result:= Result + [L];
end;

function Joined(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' | ', pLines);
end;

function Has(const pLines: TArray<string>; const pNeedle: string): Boolean;
begin
  Result:= string.Join(';', pLines).ToLower.Contains(pNeedle.ToLower);
end;

procedure TDLT4fs5ResolveDbsMembershipGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-rdmember');
  try
    Fx.Put('root\shared\SharedHelper.pas', UnitText('SharedHelper', 'function SharedThing: Integer;'#10#10'implementation'#10#10'function SharedThing: Integer;'#10'begin'#10'  Result := 7;'#10'end;'#10#10'end.'#10));
    Fx.Put('root\app\Main.pas', UnitText('Main', 'procedure RunApp;'#10#10'implementation'#10#10'uses'#10'  SharedHelper'#10'  ;'#10#10'procedure RunApp;'#10'begin'#10'  SharedThing;'#10'end;'#10#10'end.'#10));
    Fx.Put('root\app\DemoApp.dpr', 'program DemoApp;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  SharedHelper in ''..\shared\SharedHelper.pas'','#10'  Main in ''Main.pas'';'#10#10'begin'#10'  RunApp;'#10'end.'#10);
    Fx.Put('root\app2\Other.pas', UnitText('Other', 'procedure RunOther;'#10#10'implementation'#10#10'uses'#10'  SharedHelper'#10'  ;'#10#10'procedure RunOther;'#10'begin'#10'  SharedThing;'#10'end;'#10#10'end.'#10));
    Fx.Put('root\app2\DemoApp2.dpr', 'program DemoApp2;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  SharedHelper in ''..\shared\SharedHelper.pas'','#10'  Other in ''Other.pas'';'#10#10'begin'#10'  RunOther;'#10'end.'#10);
    Fx.Put('root\loose\Orphan.pas', UnitText('Orphan', 'implementation'#10#10'end.'#10));
    var Root: string:= Fx.P('root');
    var Cfg: string:= Fx.P('drag-lint.json');
    TFile.WriteAllText(Cfg, '{"settings":{"defaultPlatform":"Win64"},"indexes":{"outDir":' + TT4fRpc.JStr(Fx.Work) + ',"sections":[' +
      '{"name":"DemoApp","db":"DemoApp.sqlite","include":[' + TT4fRpc.JStr(Root + '\app\DemoApp.dpr') + ']},' +
      '{"name":"DemoApp2","db":"DemoApp2.sqlite","include":[' + TT4fRpc.JStr(Root + '\app2\DemoApp2.dpr') + ']},' +
      '{"name":"TreeWide","db":"TreeWide.sqlite","include":[' + TT4fRpc.JStr(Root) + ']}]}}'#13#10, TEncoding.ASCII);
    var DbA: string:= Fx.P('DemoApp.sqlite');
    var DbB: string:= Fx.P('DemoApp2.sqlite');
    var DbT: string:= Fx.P('TreeWide.sqlite');
    // Membership is built FILE BY FILE (the runner's deliberate choice): the reverse mapping file -> indexes is what is under test.
    TT4s1.Idx(Fx, Fx.P('root\app\Main.pas'), DbA);
    TT4s1.Idx(Fx, Fx.P('root\shared\SharedHelper.pas'), DbA);
    TT4s1.Idx(Fx, Fx.P('root\app2\Other.pas'), DbB);
    TT4s1.Idx(Fx, Fx.P('root\shared\SharedHelper.pas'), DbB);
    TT4s1.Idx(Fx, Fx.P('root\loose\Orphan.pas'), DbT);
    FRec.Add('fixture: all three indexes were built', TFile.Exists(DbA) and TFile.Exists(DbB) and TFile.Exists(DbT));
    var Qa: string:= TT3.Go(Fx, ['query', '--name', 'SharedThing', '--db', TT4fDb.Guard(DbA)]).StdOut;
    var Qb: string:= TT3.Go(Fx, ['query', '--name', 'SharedThing', '--db', TT4fDb.Guard(DbB)]).StdOut;
    FRec.Add('fixture: the sibling-folder unit is indexed in BOTH project DBs', Qa.Contains('SharedThing') and Qb.Contains('SharedThing'), 'membership is real, not assumed');
    var Shared: string:= Root + '\shared\SharedHelper.pas';
    var A: TArray<string>:= ResolveIn(Fx, Cfg, Shared, '');
    FRec.Add('it resolves to something at all', Length(A) >= 1, 'got ' + IntToStr(Length(A)) + ' line(s): ' + Joined(A));
    FRec.Add('B2.1 the project index that CONTAINS it is named', Has(A, 'DemoApp.sqlite'), Joined(A));
    FRec.Add('B2.3 both holding indexes are listed', Has(A, 'DemoApp.sqlite') and Has(A, 'DemoApp2.sqlite'), Joined(A));
    FRec.Add('a holder leads the list', (Length(A) >= 1) and (A[0].ToLower.Contains('demoapp.sqlite') or A[0].ToLower.Contains('demoapp2.sqlite')), Joined(A));
    FRec.Add('the non-holding folder index is kept as a trailing fallback, not dropped', Has(A, 'TreeWide.sqlite'), Joined(A));
    var Act: TArray<string>:= ResolveIn(Fx, Cfg, Shared, Root + '\app2\DemoApp2.dpr');
    FRec.Add('the active project breaks the tie and leads', (Length(Act) >= 1) and Act[0].ToLower.Contains('demoapp2.sqlite'), Joined(Act));
    Fx.Put('root\Latecomer.pas', UnitText('Latecomer', 'implementation'#10#10'end.'#10));
    var C: TArray<string>:= ResolveIn(Fx, Cfg, Root + '\Latecomer.pas', '');
    FRec.Add('B2.2 the folder-matched index still answers', Has(C, 'TreeWide.sqlite'), Joined(C));
    var D: TArray<string>:= ResolveIn(Fx, Cfg, Root + '\app\Main.pas', '');
    FRec.Add('a unit in the project file''s own folder resolves to its index', Has(D, 'DemoApp.sqlite'), Joined(D));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5ResolveDbsMembershipGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5ResolveDbsMembershipGuardTest.T1ResolveDbsMembershipCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ResolveDbsMembershipCheck', ['fixture: all three indexes were built', 'fixture: the sibling-folder unit is indexed in BOTH project DBs', 'it resolves to something at all',
    'B2.1 the project index that CONTAINS it is named', 'B2.3 both holding indexes are listed', 'a holder leads the list',
    'the non-holding folder index is kept as a trailing fallback, not dropped', 'the active project breaks the tie and leads', 'B2.2 the folder-matched index still answers',
    'a unit in the project file''s own folder resolves to its index']);
  TDUnitX.RegisterTestFixture(TDLT4fs5ResolveDbsMembershipGuardTest);

end.
