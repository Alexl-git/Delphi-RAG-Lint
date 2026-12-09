unit DLT.T4fs11.CyclefixMetaclassInitorder;

/// <summary>Twin of run_cyclefix_metaclass_initorder.ps1 (lane CYC3 finisher, wave 152c, FOUND-152c a; DTEST4F slice 11, 1.68/1.69, under the parity gate): the metaclass hand-over step of `cycles --plan` never says "Checked: its own initialization section makes none of these calls" when the consumer's initialization DOES make them and the init order is proved. Fixture tests\fixtures\cyclefix\metainit (MiA, MiB, MiC): a.0-a.8 with MiA first in the .dpr (the recipe, the "init order:" proof line, the "its initialization section reaches these calls" step, no "makes none" sentence, a mechanical Fix it, the edge-choice and `cuts` lines saying metaclass hand-over); b.1 / b.2 the positive control with MiB first: the same edge is refused init-order and no proof line is printed.</summary>
/// <remarks>Twin of run_cyclefix_metaclass_initorder.ps1, check for check (11 labels, loop-free). The platform Win32 library DB (RegisterClass's parameter type) is read from ONE scratch copy per process (TS11Lib.Path), never from the real DB; without the library the twin SKIPs exactly as the runner does (Assert.Pass 'SKIP'). Every engine call is a spawned process. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_metaclass_initorder.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CyclefixMetaclassInitorderTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MetainitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T3s5.Common,
  DLT.T4fs11.Common;

const
  IdA0 = 'a.0 the plan is not empty';
  IdA1 = 'a.1 recipe: metaclass hand-over';
  IdA2 = 'a.2 the proof line is printed';
  IdA3 = 'a.3 the pass step says the initialization reaches the calls';
  IdA4 = 'a.4 no "Checked: its own initialization section makes none" sentence';
  IdA5 = 'a.5 Fix it is mechanical';
  IdA6 = 'a.6 edge choice says metaclass hand-over';
  IdA7 = 'a.7 Fix it cuts line says metaclass hand-over';
  IdA8 = 'a.8 no routine-call inversion label on the metaclass edge';
  IdB1 = 'b.1 the edge mia -> mib is refused init-order';
  IdB2 = 'b.2 no proof line';

/// <summary>The runners' Get-Plan: copies the metainit fixture, rewrites the .dpr uses clause to pOrder, indexes and plans it against the library copy.</summary>
function GetPlan(pFx: TC4Fx; const pLib, pTag: string; const pOrder: array of string): string;
begin
  var Root: string:= TT3s5.Tree(pFx, 'tests\fixtures\cyclefix\metainit', pTag, False);
  var Dpr: string:= TPath.Combine(Root, 'MetaInit.dpr');
  var List: string:= '';
  for var U: string in pOrder do
    List:= List + (if List = '' then '' else ',' + #13#10) + '  ' + U + ' in ''' + U + '.pas''';
  TFile.WriteAllText(Dpr, TRegEx.Replace(TT3s5.ReadText(Dpr), 'uses\r\n[\s\S]*?;\r\n', 'uses'#13#10 + List + ';'#13#10), TEncoding.ASCII);
  var Dproj: string:= TPath.Combine(Root, 'MetaInit.dproj');
  var Db: string:= pFx.P(pTag + '.sqlite');
  TT3.Go(pFx, ['index', '--project', Dproj, '--db', Db, '--library-db', pLib], True);
  Result:= TT3s5.RunCycles(pFx, Db, 'plan-' + pTag, ['--plan', '--project', Dproj, '--library-db', pLib]).Text;
end;

procedure TDLT4fs11CyclefixMetaclassInitorderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TS11Lib.Available(False) then
  begin
    FSkip:= 'SKIP: no platform library (RegisterClass''s parameter type is read from it)';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-metainit');
  try
    var Lib: string:= TS11Lib.Path(False);
    var Plan: string:= GetPlan(Fx, Lib, 'afirst', ['MiA', 'MiB', 'MiC']);
    FRec.Add(IdA0, PsMatch(Plan, '(?m)^## Cycle 1:'), 'plan: ' + IntToStr(Length(Plan)) + ' chars');
    FRec.Add(IdA1, Plan.Contains('Recipe: **metaclass hand-over**'));
    FRec.Add(IdA2, PsMatch(Plan, '(?m)^- init order: `MiB` initializes before `MiA` in `MetaInit\.dpr`'));
    FRec.Add(IdA3, PsMatch(Plan, '(?m)^- `MiA\.pas` passes `\w+` instead of `TMiJob` \(line [\d, ]+\); its initialization section reaches these calls\.\r?$'));
    FRec.Add(IdA4, not Plan.Contains('Checked: its own initialization section makes none'));
    FRec.Add(IdA5, PsMatch(Plan, '(?m)^Fix it \(mechanical, compile-gated\):'));
    FRec.Add(IdA6, Plan.Contains('- `mia -> mib`: recipe: metaclass hand-over -- **cut by this plan**'));
    FRec.Add(IdA7, PsMatch(Plan, '(?m)^  cuts    : mia -> mib \(metaclass hand-over\) \(chosen\)'));
    FRec.Add(IdA8, not PsMatch(Plan, '(?m)mia -> mib.{0,30}routine-call inversion'));
    Plan:= GetPlan(Fx, Lib, 'bfirst', ['MiB', 'MiA', 'MiC']);
    FRec.Add(IdB1, PsMatch(Plan, '(?m)^- `mia -> mib`: .*refused: init-order --'));
    FRec.Add(IdB2, not PsMatch(Plan, '(?m)^- init order:'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11CyclefixMetaclassInitorderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CyclefixMetaclassInitorderTest.T1MetainitCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MetainitCheck', [IdA0, IdA1, IdA2, IdA3, IdA4, IdA5, IdA6, IdA7, IdA8, IdB1, IdB2]);
  TDUnitX.RegisterTestFixture(TDLT4fs11CyclefixMetaclassInitorderTest);

end.
