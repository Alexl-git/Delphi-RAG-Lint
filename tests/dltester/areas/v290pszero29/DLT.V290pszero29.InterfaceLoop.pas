unit DLT.V290pszero29.InterfaceLoop;

/// <summary>Test-InterfaceLoop of charts\src\Emit-Common.ps1 on hand-built edge maps: a loop of interface uses is found when it
/// is the whole cycle and when it is a part of one; a cycle that crosses an implementation use is none.</summary>
/// <remarks>Twin of tests\autotest\run_charts_interface_loop.ps1: 3 checks = 3 tests, the same labels. Two of them are the
/// controls that a function which always answers True is caught. Category v290pszero29.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_charts_interface_loop.ps1 twin.</summary>
  [TestFixture]
  [Category('v290pszero29')]
  TDLPz29InterfaceLoopTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Asks the function once per edge map.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">The runner's label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure Pz29InterfaceLoopCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.WorkDir,
  DLT.V290pszero29.Common;

const
  PWSH = 'pwsh.exe';
  ID_SHAPES = 'A-CY-ILOOP ring/mixIn/mixNo = True/True/False';
  ID_NONE = 'an all-implementation cycle is NOT an interface loop';
  ID_CONTROL = 'a wrong expectation is seen to fail (the comparison can fail)';
  NODES = '@(''a'', ''b'', ''c'')';

{ One question: the edges as "from|to" with i = interface, m = implementation. }
function LoopCall(const pEdges: array of string): string;
begin
  var Map: string:= '';
  for var E: string in pEdges do
    Map:= Map + TPsSubject.Quote(E.Substring(2)) + ' = [pscustomobject]@{ section = ' +
      TPsSubject.Quote(if E.StartsWith('i:') then 'interface' else 'implementation') + ' }; ';
  Result:= 'Test-InterfaceLoop @{ ' + Map + '} ' + NODES;
end;

procedure TDLPz29InterfaceLoopTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('pz29iloop');
  try
    var A: TArray<TPsAnswer>:= TPsSubject.Ask(PWSH, Work, TDLPaths.Repo('charts\src\Emit-Common.ps1'), [
      LoopCall(['i:a|b', 'i:b|c', 'i:c|a']),
      LoopCall(['i:a|b', 'm:b|a', 'i:b|c', 'i:c|b']),
      LoopCall(['i:a|b', 'i:b|c', 'm:c|a']),
      LoopCall(['m:a|b', 'm:b|c', 'm:c|a'])]);
    var Got: string:= A[0].Item(0) + '/' + A[1].Item(0) + '/' + A[2].Item(0);
    var Detail: string:= 'got ' + Got + ' ' + A[0].Error;
    FRec.Add(ID_SHAPES, Got = 'True/True/False', Detail);
    FRec.Add(ID_NONE, A[3].Item(0) = 'False', A[3].Text);
    FRec.Add(ID_CONTROL, (Got <> 'True/True/True') and (A[0].Error = ''), Detail);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPz29InterfaceLoopTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPz29InterfaceLoopTest.Pz29InterfaceLoopCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Pz29InterfaceLoopCheck', [ID_SHAPES, ID_NONE, ID_CONTROL]);
  TDUnitX.RegisterTestFixture(TDLPz29InterfaceLoopTest);

end.
