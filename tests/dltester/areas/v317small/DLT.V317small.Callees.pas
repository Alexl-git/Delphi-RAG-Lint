unit DLT.V317small.Callees;

/// <summary>The parse cache keeps the trees of callee files over Clear, within a byte budget, so the flow checker
/// does not parse a called unit again for every file that calls it.</summary>
/// <remarks>Category v317small.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAstParseCache.GetCallee / KeepCallees.</summary>
  [TestFixture]
  [Category('v317small')]
  TDLTV317CalleesTest = class
  strict private
    FWork: string;
    function ParsesOfTwoCallers(pBudget: Int64): Int64;
  public
    /// <summary>Writes the callee unit.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it and drops what is kept.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A callee within the budget is parsed once for two callers.</summary>
    [Test] procedure Callee_IsParsedOnce;
    /// <summary>Control: without a budget, and above it, Clear drops the tree as before.</summary>
    [Test] procedure Callee_WithoutBudget_IsParsedAgain;
    /// <summary>The kept tree also serves the file's own turn, and then stays.</summary>
    [Test] procedure Callee_ServesItsOwnTurn;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DRagLint.Diagnostics.ParseCache,
  DLT.WorkDir;

const
  CALLEE = 'unit Callee;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  AMPLE = 1_000_000;

procedure TDLTV317CalleesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v317callees');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'Callee.pas'), CALLEE);
end;

procedure TDLTV317CalleesTest.TearDownFixture;
begin
  TAstParseCache.KeepCallees(0);
  TAstParseCache.Clear;
  TDLWorkDir.Drop(FWork);
end;

function TDLTV317CalleesTest.ParsesOfTwoCallers(pBudget: Int64): Int64;
begin
  var Callee: string:= TPath.Combine(FWork, 'Callee.pas');
  TAstParseCache.Clear;
  TAstParseCache.KeepCallees(pBudget);
  var Before: Int64:= TAstParseCache.Parses;
  Assert.IsTrue(TAstParseCache.GetCallee(Callee).Tree <> nil);
  TAstParseCache.Clear;
  Assert.IsTrue(TAstParseCache.GetCallee(Callee).Tree <> nil);
  TAstParseCache.Clear;
  Result:= TAstParseCache.Parses - Before;
end;

procedure TDLTV317CalleesTest.Callee_IsParsedOnce;
begin
  Assert.AreEqual(Int64(1), ParsesOfTwoCallers(AMPLE));
end;

procedure TDLTV317CalleesTest.Callee_WithoutBudget_IsParsedAgain;
begin
  Assert.AreEqual(Int64(2), ParsesOfTwoCallers(0), 'no budget');
  Assert.AreEqual(Int64(2), ParsesOfTwoCallers(Length(CALLEE) - 1), 'above the budget');
end;

procedure TDLTV317CalleesTest.Callee_ServesItsOwnTurn;
begin
  var Callee: string:= TPath.Combine(FWork, 'Callee.pas');
  TAstParseCache.Clear;
  TAstParseCache.KeepCallees(AMPLE);
  var Before: Int64:= TAstParseCache.Parses;
  TAstParseCache.GetCallee(Callee);
  TAstParseCache.Clear;
  TAstParseCache.Get(Callee);
  TAstParseCache.Clear;
  TAstParseCache.GetCallee(Callee);
  TAstParseCache.Clear;
  Assert.AreEqual(Int64(1), TAstParseCache.Parses - Before);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV317CalleesTest);

end.
