unit DLT.T4ds1.FindUnitMultidb;

/// <summary>Twin of run_find_unit_multidb.ps1: find-unit with a LIBRARY store and a PROJECT store (--db twice) resolves the symbol across both, appends inside an existing uses clause, is order independent, reports "already in the uses clause" (the positive control no single store can pass), refuses when a store does not index the target file, and still writes a fresh block for a file with no uses clause (de-vacuator).</summary>
/// <remarks>All 9 checks (1:1). Four fixture units in tests\dltester\areas\t4ds1\fixtures\findunit; the library DB keeps the `library-` file name prefix the engine uses to tell the two apart. Every engine call is a spawned engine (TT3.Go) in a scratch folder. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_find_unit_multidb.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1FindUnitMultidbTest = class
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
    procedure T1FindUnitMultidbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

/// <summary>find-unit --name N --in file --db .. --db .. --quiet; stdout and stderr merged.</summary>
function FindUnit(pFx: TC4Fx; const pName, pInFile: string; const pDbs: array of string; out pExit: Integer): string;
begin
  var A: TArray<string>:= ['find-unit', '--name', pName, '--in', pInFile];
  for var D: string in pDbs do
    A:= A + ['--db', D];
  A:= A + ['--quiet'];
  var R: TDLProcResult:= TT3.Go(pFx, A);
  pExit:= R.ExitCode;
  Result:= R.Both.TrimRight([#10, #13]);
end;

procedure TDLT4ds1FindUnitMultidbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1finduni');
  try
    Fx.Put('libsrc\LibWidget.pas', TT4.Fix('findunit\LibWidget.pas.txt'));
    Fx.Put('libsrc\LibHelper.pas', TT4.Fix('findunit\LibHelper.pas.txt'));
    Fx.Put('projsrc\ProjApp.pas', TT4.Fix('findunit\ProjApp.pas.txt'));
    Fx.Put('projsrc\ProjBare.pas', TT4.Fix('findunit\ProjBare.pas.txt'));
    var LibDb: string:= Fx.P('library-Test.sqlite');
    var ProjDb: string:= Fx.P('proj.sqlite');
    var RL: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('libsrc'), '--db', LibDb, '--quiet']);
    FRec.Add('index library-Test.sqlite', RL.ExitCode = 0, 'exit=' + IntToStr(RL.ExitCode) + '; ' + RL.Both);
    var RP: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('projsrc'), '--db', ProjDb, '--quiet']);
    FRec.Add('index proj.sqlite', RP.ExitCode = 0, 'exit=' + IntToStr(RP.ExitCode) + '; ' + RP.Both);
    var AppFile: string:= Fx.P('projsrc\ProjApp.pas');
    var BareFile: string:= Fx.P('projsrc\ProjBare.pas');
    var X: Integer;
    var R: string:= FindUnit(Fx, 'TWidget', AppFile, [LibDb, ProjDb], X);
    FRec.Add('ASSERT: resolves LibWidget (used to say "Could not resolve")', R.Contains('LibWidget') and (X = 0), 'exit=' + IntToStr(X) + '; ' + R);
    FRec.Add('ASSERT: appends INSIDE the existing clause, not as a fresh block', TRegEx.IsMatch(R, 'insert at L\d+:C\d+') and not R.Contains('uses LibWidget;'), R);
    var RSwap: string:= FindUnit(Fx, 'TWidget', AppFile, [ProjDb, LibDb], X);
    FRec.Add('ASSERT: the two orders agree, so the answer is no longer order-dependent', RSwap = R, 'swapped=' + RSwap + ' original=' + R);
    var RAlready: string:= FindUnit(Fx, 'THelper', AppFile, [LibDb, ProjDb], X);
    FRec.Add('ASSERT: THelper reports its unit is ALREADY in the uses clause', RAlready.Contains('already in the uses clause') and (X = 0), 'exit=' + IntToStr(X) + '; ' + RAlready);
    var RLibOnly: string:= FindUnit(Fx, 'TWidget', AppFile, [LibDb], X);
    FRec.Add('ASSERT: library-only proposes NO edit rather than a second uses clause', not RLibOnly.Contains('uses LibWidget;') and (X = 1), 'exit=' + IntToStr(X) + '; ' + RLibOnly);
    var RBare: string:= FindUnit(Fx, 'TWidget', BareFile, [LibDb, ProjDb], X);
    FRec.Add('ASSERT: ProjBare (no uses clause, and INDEXED) still gets a fresh block', RBare.Contains('uses LibWidget;') and (X = 0), 'exit=' + IntToStr(X) + '; ' + RBare);
    var RMissing: string:= FindUnit(Fx, 'TNoSuchTypeAnywhere', AppFile, [LibDb, ProjDb], X);
    FRec.Add('control: a genuinely absent symbol still reports "Could not resolve" / exit 1', RMissing.Contains('Could not resolve') and (X = 1), 'exit=' + IntToStr(X) + '; ' + RMissing);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds1FindUnitMultidbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1FindUnitMultidbTest.T1FindUnitMultidbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FindUnitMultidbCheck', ['index library-Test.sqlite', 'index proj.sqlite', 'ASSERT: resolves LibWidget (used to say "Could not resolve")',
    'ASSERT: appends INSIDE the existing clause, not as a fresh block', 'ASSERT: the two orders agree, so the answer is no longer order-dependent',
    'ASSERT: THelper reports its unit is ALREADY in the uses clause', 'ASSERT: library-only proposes NO edit rather than a second uses clause',
    'ASSERT: ProjBare (no uses clause, and INDEXED) still gets a fresh block', 'control: a genuinely absent symbol still reports "Could not resolve" / exit 1']);
  TDUnitX.RegisterTestFixture(TDLT4ds1FindUnitMultidbTest);

end.
