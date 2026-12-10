unit DLT.T4cs5.RenameIncRefuse;

/// <summary>Twin of run_rename_inc_refuse.ps1 (wave 3 lane I stopgap): `rename` REFUSES (exit 2, names the .inc file, says include, sources byte-identical) in all four forms (legacy --dry-run / --apply, --kind symbol plan / --apply) when the old name occurs as an identifier in an .inc the index holds (A); proceeds when the include mentions it only in a comment and a string (B, control: exit 0, declaration rewritten); and refuses renaming a UNIT whose only other use is a uses entry in shared\IncB.Uses.inc, an include with no files row (C, N-06).</summary>
/// <remarks>21 runner checks -> 21 tests, 1:1. Spawned engine, stdout and stderr merged as the runner's 2>&1; UNGATED switch set for the run. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_inc_refuse.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5RenameIncRefuseTest = class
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
    procedure T1IncRefuseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4cs5.Common;  // dl:ok uses-global-census@34d1 -- REVIEWED 2026-12-07 LINT168: the twin names only the s5_ungated const of the shared Common unit by design: Common is the one fixture-constants unit of the area and the twins must stay independent of its other helpers

type
  /// <summary>One rename form of fixture A.</summary>
  TS5Form = record
    Name: string;
    Args: TArray<string>;
  end;

function Forms: TArray<TS5Form>;
begin
  SetLength(Result, 4);  // dl:ok magic-literal@022c -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  Result[0].Name:= 'legacy --dry-run';
  Result[0].Args:= ['--qname', 'uHost.Helper', '--to', 'Helper2', '--dry-run'];
  Result[1].Name:= 'legacy --apply';
  Result[1].Args:= ['--qname', 'uHost.Helper', '--to', 'Helper2', '--apply'];
  Result[2].Name:= '--kind symbol plan';
  Result[2].Args:= ['--kind', 'symbol', '--name', 'uHost.Helper', '--to', 'Helper2'];
  Result[3].Name:= '--kind symbol --apply';
  Result[3].Args:= ['--kind', 'symbol', '--name', 'uHost.Helper', '--to', 'Helper2', '--apply'];
end;

const
  ID_A_UNCHANGED = 'A sources unchanged';
  ID_B_EXIT = 'B legacy --apply exits 0';
  ID_B_DECL = 'B declaration rewritten';
  ID_C_INDEX = 'C index exits 0';
  ID_C_EXIT = 'C rename of unit IncA exits 2';
  ID_C_NAMES = 'C names shared\IncB.Uses.inc';
  ID_C_UNCHANGED = 'C sources unchanged';

/// <summary>All check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['A index exits 0'];
  for var F: TS5Form in Forms do
    Result:= Result + ['A ' + F.Name + ' exits 2', 'A ' + F.Name + ' names body.inc', 'A ' + F.Name + ' says include'];
  Result:= Result + [ID_A_UNCHANGED, 'B index exits 0', ID_B_EXIT, ID_B_DECL, ID_C_INDEX, ID_C_EXIT, ID_C_NAMES, ID_C_UNCHANGED];
end;

const
  HOST_UNIT = '''
    unit uHost;

    interface

    function Helper: Integer;
    procedure DoWork;

    implementation

    function Helper: Integer;
    begin
      Result:= 1;
    end;

    procedure DoWork;
    var
      X: Integer;
    begin
      {$I body.inc}
    end;

    end.
    ''';

procedure TDLT4cs5RenameIncRefuseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= S5SetEnv(S5_UNGATED, '1');
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5increfuse');
  try
    var NewFx: TFunc<string, string, string>:= function(pName: string; pInc: string): string
      begin
        Result:= Fx.P(pName);
        Fx.Put(pName + '\src\uHost.pas', HOST_UNIT);
        Fx.Put(pName + '\src\body.inc', pInc);
        var Ix: TDLProcResult:= S5Go(Fx, Result, ['index', Fx.P(pName + '\src'), '--db', Fx.P(pName + '\idx.sqlite')]);
        FRec.Add(pName + ' index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
      end;
    var Ren: TFunc<string, TArray<string>, TDLProcResult>:= function(pName: string; pArgs: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['rename'];
        A:= A + pArgs + ['--db', Fx.P(pName + '\idx.sqlite')];
        Result:= S5Go(Fx, Fx.P(pName), A);
      end;
    // A: the include USES the name -> refuse
    NewFx('A', '  X:= Helper; { Helper }');
    var Before: string:= S5Tree(Fx.P('A\src'), False, nil);
    for var F: TS5Form in Forms do
    begin
      var R: TDLProcResult:= Ren('A', F.Args);
      FRec.Add('A ' + F.Name + ' exits 2', R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode));
      FRec.Add('A ' + F.Name + ' names body.inc', C4Rx(R.Both, 'body\.inc'), R.Both);
      FRec.Add('A ' + F.Name + ' says include', C4Rx(R.Both, 'include'), R.Both);
    end;
    FRec.Add(ID_A_UNCHANGED, S5Tree(Fx.P('A\src'), False, nil) = Before, '');
    // B: name only in a comment and a string -> proceeds
    NewFx('B', '  // Helper'#13#10'  X:= Length(''Helper''); (* Helper *)');
    var R: TDLProcResult:= Ren('B', ['--qname', 'uHost.Helper', '--to', 'Helper2', '--apply']);
    FRec.Add(ID_B_EXIT, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(ID_B_DECL, S5Cx(Fx.Text('B\src\uHost.pas'), 'function Helper2: Integer;'), '');
    // C: a unit used from an include with no files row
    var CDir: string:= Fx.P('C');
    Fx.CopyFixture('tests\fixtures\cyclefix\incuses', 'C');
    TDirectory.CreateDirectory(TPath.Combine(CDir, 'shared'));
    TFile.Move(TPath.Combine(CDir, 'IncB.Uses.inc'), TPath.Combine(CDir, 'shared\IncB.Uses.inc'));
    var CDb: string:= Fx.P('C.sqlite');
    var Ix: TDLProcResult:= S5Go(Fx, Fx.Work, ['index', '--project', TPath.Combine(CDir, 'IncUses.dproj'), '--db', CDb, '--library-db', 'none']);
    FRec.Add(ID_C_INDEX, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var Exts: TArray<string>:= ['.pas', '.inc', '.dpr'];
    var CSnap: string:= S5Tree(CDir, True, Exts);
    var C: TDLProcResult:= S5Go(Fx, Fx.Work, ['rename', '--kind', 'symbol', '--name', 'IncA', '--to', 'IncZ', '--apply', '--db', CDb]);
    FRec.Add(ID_C_EXIT, C.ExitCode = 2, 'exit=' + IntToStr(C.ExitCode));
    FRec.Add(ID_C_NAMES, C4Rx(C.Both, 'shared\\IncB\.Uses\.inc'), C.Both);
    FRec.Add(ID_C_UNCHANGED, S5Tree(CDir, True, Exts) = CSnap, '');
  finally
    Fx.Free;
    S5RestoreEnv(S5_UNGATED, Saved);
  end;
end;

procedure TDLT4cs5RenameIncRefuseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5RenameIncRefuseTest.T1IncRefuseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IncRefuseCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4cs5RenameIncRefuseTest);

end.
