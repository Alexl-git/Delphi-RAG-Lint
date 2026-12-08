unit DLT.T3s4.RenameQnameLocalHints;

/// <summary>Twin of run_rename_qname_local_hints.ps1. IDE-test finding (1.40), legacy `rename --qname` path: a bare name that matches nothing exits 1 and says to qualify it with up to 5 candidate qnames (the asking file first); renaming a routine-local symbol (local var / const) prints no "unresolved reference" notes about other units' same-named refs.</summary>
/// <remarks>Same 14 checks as the runner (2 local-rename, 3 bare-name, 2 ranking, 2 unknown-qname arms plus the local-const pair -> 14 tests). The runner's DRAGLINT_RENAME_TEST_UNGATED=1 is set for the fixture and restored after. Every call is a spawned hermetic engine (the runner's engine copy has no library in this fixture either). Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_qname_local_hints.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenameQnameLocalHintsTest = class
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
    procedure T1RenameQnameLocalHintsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s4.Common;

const
  UNIT1 =
    'unit Unit1;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TA = class'#13#10'  public'#13#10'    procedure Go;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure TA.Go;'#13#10'const'#13#10'  K = 3;'#13#10'var'#13#10'  R: Integer;'#13#10'begin'#13#10'  R:= K;'#13#10 +
    '  Inc(R, K);'#13#10'end;'#13#10#13#10'end.'#13#10;
  UNIT2 =
    'unit Unit2;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TB = class'#13#10'  public'#13#10'    R: Integer;'#13#10'    K: Integer;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'end.'#13#10;
  UNIT3 =
    'unit Unit3;'#13#10#13#10'interface'#13#10#13#10'procedure Go;'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  ExtLib;'#13#10#13#10'procedure Go;'#13#10'begin'#13#10 +
    '  ExtThing.R:= 2;'#13#10'  ExtThing.K:= 2;'#13#10'end;'#13#10#13#10'end.'#13#10;

procedure TDLT3s4RenameQnameLocalHintsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4qnamehints');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    var Src: string:= Fx.P('src');
    TT3s4.PutAscii(Src + '\Unit1.pas', UNIT1);
    TT3s4.PutAscii(Src + '\Unit2.pas', UNIT2);
    TT3s4.PutAscii(Src + '\Unit3.pas', UNIT3);
    var Db: string:= Fx.P('fx.sqlite');
    TT3s4.Eng(Fx, ['index', Src, '--db', Db]);
    var R: TDLProcResult:= TT3s4.Eng(Fx, ['rename', '--qname', 'Unit1.TA.Go.R', '--to', 'ARect', '--db', Db, '--dry-run']);
    FRec.Add('local rename exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' out=' + R.Both);
    FRec.Add('local rename finds the edits', C4Rx(R.Both, 'Dry run: [1-9]'), R.Both);
    FRec.Add('no unresolved-reference note for a routine-local target', not C4Rx(R.Both, 'unresolved reference'), R.Both);
    R:= TT3s4.Eng(Fx, ['rename', '--qname', 'Unit1.TA.Go.K', '--to', 'Limit', '--db', Db, '--dry-run']);
    FRec.Add('local CONST rename exits 0 with edits', (R.ExitCode = 0) and C4Rx(R.Both, 'Dry run: [1-9]'), R.Both);
    FRec.Add('no unresolved-reference note for a local const', not C4Rx(R.Both, 'unresolved reference'), R.Both);
    R:= TT3s4.Eng(Fx, ['rename', '--qname', 'R', '--to', 'ARect', '--db', Db, '--dry-run']);
    FRec.Add('bare name exits 1', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('message keeps the No edits computed prefix', C4Rx(R.Both, 'No edits computed for R'), R.Both);
    FRec.Add('message says to qualify', C4Rx(R.Both, 'qualif'), R.Both);
    FRec.Add('message lists the local candidate qname', C4Rx(R.Both, 'Unit1\.TA\.Go\.R'), R.Both);
    FRec.Add('message lists the field candidate qname', C4Rx(R.Both, 'Unit2\.TB\.R'), R.Both);
    R:= TT3s4.Eng(Fx, ['rename', '--qname', 'R', '--to', 'ARect', '--in', Src + '\Unit2.pas', '--db', Db, '--dry-run']);
    var I2: Integer:= R.Both.IndexOf('Unit2.TB.R');
    var I1: Integer:= R.Both.IndexOf('Unit1.TA.Go.R');
    FRec.Add('asking file Unit2: its own candidate is listed before Unit1''s', (I2 >= 0) and (I1 >= 0) and (I2 < I1), R.Both);
    R:= TT3s4.Eng(Fx, ['rename', '--qname', 'R', '--to', 'ARect', '--db', Db, '--dry-run']);
    FRec.Add('no --in: alphabetical (Unit1 before Unit2)', (R.Both.IndexOf('Unit1.TA.Go.R') >= 0) and (R.Both.IndexOf('Unit1.TA.Go.R') < R.Both.IndexOf('Unit2.TB.R')), R.Both);
    R:= TT3s4.Eng(Fx, ['rename', '--qname', 'Unit1.TA.Nope', '--to', 'X', '--db', Db, '--dry-run']);
    FRec.Add('unknown qname exits 1', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('unknown qname message intact', C4Rx(R.Both, 'No edits computed for Unit1\.TA\.Nope \(symbol may not exist\)'), R.Both);
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
    Fx.Free;
  end;
end;

procedure TDLT3s4RenameQnameLocalHintsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenameQnameLocalHintsTest.T1RenameQnameLocalHintsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameQnameLocalHintsCheck', ['local rename exits 0', 'local rename finds the edits', 'no unresolved-reference note for a routine-local target',
    'local CONST rename exits 0 with edits', 'no unresolved-reference note for a local const', 'bare name exits 1', 'message keeps the No edits computed prefix',
    'message says to qualify', 'message lists the local candidate qname', 'message lists the field candidate qname',
    'asking file Unit2: its own candidate is listed before Unit1''s', 'no --in: alphabetical (Unit1 before Unit2)', 'unknown qname exits 1', 'unknown qname message intact']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenameQnameLocalHintsTest);

end.
