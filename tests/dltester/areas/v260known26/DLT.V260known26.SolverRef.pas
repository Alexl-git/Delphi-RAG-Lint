unit DLT.V260known26.SolverRef;

/// <summary>KNOWN26 item 9: an analysis created in the argument list of TDataFlowSolver.Solve is freed (a const interface
/// parameter takes no reference, so before 2.6 it leaked).</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Counts the destructor of an analysis.</summary>
  [TestFixture]
  [Category('v260known26')]
  TDLTV260SolverRefTest = class
  public
    /// <summary>The object made in the argument list is destroyed when Solve returns.</summary>
    [Test] procedure InlineAnalysis_IsFreed;
    /// <summary>Control: an analysis a variable holds outlives the call and is destroyed once.</summary>
    [Test] procedure HeldAnalysis_IsKept;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Analysis.Cfg,
  DRagLint.Analysis.DataFlow;

type
  TCounted = class(TInterfacedObject, IDataFlowAnalysis<Integer>)
  public
    class var Destroyed: Integer;
    destructor Destroy; override;
    function Direction: TFlowDir;
    function Bottom: Integer;
    function Boundary: Integer;
    function Join(const A, B: Integer): Integer;
    function Transfer(const ABlock: TCfgBlock; const AIn: Integer): Integer;
    function Equals(const A, B: Integer): Boolean; reintroduce;
  end;

destructor TCounted.Destroy;
begin
  Inc(Destroyed);
  inherited;
end;

function TCounted.Direction: TFlowDir;
begin
  Result:= fdForward;
end;

function TCounted.Bottom: Integer;
begin
  Result:= 0;
end;

function TCounted.Boundary: Integer;
begin
  Result:= 1;
end;

function TCounted.Join(const A, B: Integer): Integer;
begin
  Result:= A or B;
end;

function TCounted.Transfer(const ABlock: TCfgBlock; const AIn: Integer): Integer;
begin
  Result:= AIn;
end;

function TCounted.Equals(const A, B: Integer): Boolean;
begin
  Result:= A = B;
end;

procedure SolveInline(const pCfg: TCfg);
begin
  var StateIn, StateOut: TArray<Integer>;
  TDataFlowSolver<Integer>.Solve(pCfg, TCounted.Create, StateIn, StateOut);  // dl:ok class-passed-as-interface@7aab -- REVIEWED 2026-12-24 SELFLZ26: the instance created in the argument is the shape under test
end;

procedure TDLTV260SolverRefTest.InlineAnalysis_IsFreed;
begin
  var Cfg: TCfg:= TCfg.Create;
  try
    TCounted.Destroyed:= 0;
    SolveInline(Cfg);
    Assert.AreEqual(1, TCounted.Destroyed);
  finally
    Cfg.Free;
  end;
end;

procedure TDLTV260SolverRefTest.HeldAnalysis_IsKept;
begin
  var Cfg: TCfg:= TCfg.Create;
  try
    TCounted.Destroyed:= 0;
    var StateIn, StateOut: TArray<Integer>;
    var Held: IDataFlowAnalysis<Integer>:= TCounted.Create;
    TDataFlowSolver<Integer>.Solve(Cfg, Held, StateIn, StateOut);
    Assert.AreEqual(0, TCounted.Destroyed);
    Held:= nil;
    Assert.AreEqual(1, TCounted.Destroyed);
  finally
    Cfg.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260SolverRefTest);

end.