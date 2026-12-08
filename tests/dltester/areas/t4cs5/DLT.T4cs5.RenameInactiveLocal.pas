unit DLT.T4cs5.RenameInactiveLocal;

/// <summary>Twin of run_rename_inactive_local.ps1 (RN 149): `rename --qname` and `rename --kind symbol` over a routine-local accept the routine's own tokens inside an inactive {$IFDEF} branch (5 edits in the dry run, including L18:C3, no refusal), as `--kind param` already did; the control is a unit-level variable whose inactive-branch token is still refused [no-ref-occurrence].</summary>
/// <remarks>3 runner checks (2 forms + 1 control) -> 3 tests, 1:1. The fixture is the committed RtA.pas copied into a scratch folder; spawned engine; UNGATED switch set for the run. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_inactive_local.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5RenameInactiveLocalTest = class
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
    procedure T1InactiveLocalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4cs5.Common;  // dl:ok uses-global-census@34d1 -- REVIEWED 2026-12-07 LINT168: the twin names only the s5_ungated const of the shared Common unit by design: Common is the one fixture-constants unit of the area and the twins must stay independent of its other helpers

const
  ID_QNAME = 'local via --qname: 5 edits incl. the inactive branch, no refusal';
  ID_KIND = 'local via --kind symbol --qname: 5 edits incl. the inactive branch, no refusal';
  ID_CONTROL = 'control: a unit-level variable stays refused [no-ref-occurrence]';

procedure TDLT4cs5RenameInactiveLocalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= S5SetEnv(S5_UNGATED, '1');
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5inactive');
  try
    Fx.CopyFixture('tests\fixtures\refactor\rename\inactive_local');
    var Ix: TDLProcResult:= S5Go(Fx, Fx.Work, ['index', '.', '--db', 'db.sqlite', '--library-db', 'none']);
    var Dry: TFunc<TArray<string>, string, string>:= function(pForm: TArray<string>; pName: string): string
      begin
        var A: TArray<string>:= ['rename'];
        A:= A + pForm + [pName, '--to', (if pName = 'RtA.Glob' then 'G2' else 'Acc'), '--db', 'db.sqlite', '--library-db', 'none', '--dry-run'];
        Result:= S5Go(Fx, Fx.Work, A).Both;
      end;
    var O: string:= Dry(['--qname'], 'RtA.Go.Tmp');
    FRec.Add(ID_QNAME, C4Rx(O, 'Dry run: 5 edit') and C4Rx(O, 'L18:C3') and not C4Rx(O, 'refused'), 'index=' + IntToStr(Ix.ExitCode) + ' ' + O);
    O:= Dry(['--kind', 'symbol', '--qname'], 'RtA.Go.Tmp');
    FRec.Add(ID_KIND, C4Rx(O, 'Dry run: 5 edit') and C4Rx(O, 'L18:C3') and not C4Rx(O, 'refused'), O);
    O:= Dry(['--qname'], 'RtA.Glob');
    FRec.Add(ID_CONTROL, C4Rx(O, 'refused \[no-ref-occurrence\]'), O);
  finally
    Fx.Free;
    S5RestoreEnv(S5_UNGATED, Saved);
  end;
end;

procedure TDLT4cs5RenameInactiveLocalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5RenameInactiveLocalTest.T1InactiveLocalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InactiveLocalCheck', [ID_QNAME, ID_KIND, ID_CONTROL]);
  TDUnitX.RegisterTestFixture(TDLT4cs5RenameInactiveLocalTest);

end.
