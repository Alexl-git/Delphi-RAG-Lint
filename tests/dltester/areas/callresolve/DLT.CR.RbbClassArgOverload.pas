unit DLT.CR.RbbClassArgOverload;

/// <summary>Same-arity overloads that differ only by a CLASS / CLASS-REFERENCE parameter type are told
/// apart by the declared type of a plain-identifier argument; no exact match, an expression argument or
/// a derived type leaves the tie ambiguous.</summary>
/// <remarks>Twin of tests\callresolve\run_rbb_class_arg_overload.ps1 (7 checks -> 7 tests, same
/// expectations; source in tests\callresolve\fixtures\rbbclass). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_rbb_class_arg_overload.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrRbbClassArgOverloadTest = class
  strict private
    FWork: string;
    FRows: TDLSqlResult;
    function SiteRow(const pFrom, pCallee: string): Integer;
    procedure CertainTo(const pFrom, pCallee, pPattern: string);
    procedure StaysAmbiguous(const pFrom, pCallee: string);
  public
    /// <summary>Stages and indexes the fixture, reads the FindInfo / Show edges.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>the probe returned edges (instrument check).</summary>
    [Test] procedure ProbeReturnedEdges;
    /// <summary>DriveClass binds FindInfo(TClass), certain, ref bound.</summary>
    [Test] procedure ClassParamBindsTClassOverload;
    /// <summary>DriveInstance binds FindInfo(TObject), certain, ref bound.</summary>
    [Test] procedure InstanceParamBindsTObjectOverload;
    /// <summary>DriveInstanceExpr stays ambiguous (an expression, not a plain identifier).</summary>
    [Test] procedure ExpressionStaysAmbiguous;
    /// <summary>DriveDerived stays ambiguous (TThing matches neither type exactly).</summary>
    [Test] procedure DerivedStaysAmbiguous;
    /// <summary>DriveComponent stays ambiguous (TComponent matches neither TObject nor TPersistent exactly).</summary>
    [Test] procedure ComponentStaysAmbiguous;
    /// <summary>DriveBothExact binds Show(TPersistent), certain (exact wins over the TObject overload).</summary>
    [Test] procedure ExactWinsOverBaseOverload;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.CR.G1,
  DLT.WorkDir;

const
  MIN_EDGES = 6; // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1a: the runner's lower bound of probe edges

function TDLCrRbbClassArgOverloadTest.SiteRow(const pFrom, pCallee: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if (FRows.Cell(I, 'from_name') = pFrom) and (FRows.Cell(I, 'callee') = pCallee) then
      Exit(I);
end;

procedure TDLCrRbbClassArgOverloadTest.CertainTo(const pFrom, pCallee, pPattern: string);
begin
  var I: Integer:= SiteRow(pFrom, pCallee);
  Assert.IsTrue(I >= 0, 'no edge from ' + pFrom);
  Assert.IsTrue((FRows.Cell(I, 'conf') = 'certain') and TRegEx.IsMatch(FRows.Cell(I, 'sig'), pPattern) and (FRows.Cell(I, 'ref_bound') = '1'),
    'conf=' + FRows.Cell(I, 'conf') + ' ref_bound=' + FRows.Cell(I, 'ref_bound') + ' sig=' + FRows.Cell(I, 'sig'));
end;

procedure TDLCrRbbClassArgOverloadTest.StaysAmbiguous(const pFrom, pCallee: string);
begin
  var I: Integer:= SiteRow(pFrom, pCallee);
  Assert.IsTrue(I >= 0, 'no edge from ' + pFrom);
  Assert.AreEqual('ambiguous', FRows.Cell(I, 'conf'), 'sig=' + FRows.Cell(I, 'sig'));
end;

procedure TDLCrRbbClassArgOverloadTest.SetupFixture;
begin
  var Src: string;
  FWork:= TG1.StageFolder('rbbclass', 'rbbclass', Src);
  var Db: string:= TPath.Combine(FWork, 'rbbclassarg.sqlite');
  TCR.Index(Src, Db, FWork);
  FRows:= TCR.Sql(Db, FWork,
    'SELECT enc.name AS from_name, r.name_text AS callee, ce.confidence AS conf, tgt.signature AS sig, ' +
    '(r.symbol_id = ce.target_symbol_id) AS ref_bound FROM refs r JOIN call_edges ce ON ce.ref_id = r.id ' +
    'JOIN symbols enc ON enc.id = r.enclosing_symbol_id JOIN symbols tgt ON tgt.id = ce.target_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.name_text IN (''FindInfo'', ''Show'')');
end;

procedure TDLCrRbbClassArgOverloadTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrRbbClassArgOverloadTest.ProbeReturnedEdges;
begin
  Assert.IsTrue(FRows.RowCount >= MIN_EDGES, 'edges=' + FRows.RowCount.ToString);
end;

procedure TDLCrRbbClassArgOverloadTest.ClassParamBindsTClassOverload;
begin
  CertainTo('DriveClass', 'FindInfo', 'AClass: TClass');
end;

procedure TDLCrRbbClassArgOverloadTest.InstanceParamBindsTObjectOverload;
begin
  CertainTo('DriveInstance', 'FindInfo', 'Instance: TObject');
end;

procedure TDLCrRbbClassArgOverloadTest.ExpressionStaysAmbiguous;
begin
  StaysAmbiguous('DriveInstanceExpr', 'FindInfo');
end;

procedure TDLCrRbbClassArgOverloadTest.DerivedStaysAmbiguous;
begin
  StaysAmbiguous('DriveDerived', 'FindInfo');
end;

procedure TDLCrRbbClassArgOverloadTest.ComponentStaysAmbiguous;
begin
  StaysAmbiguous('DriveComponent', 'Show');
end;

procedure TDLCrRbbClassArgOverloadTest.ExactWinsOverBaseOverload;
begin
  CertainTo('DriveBothExact', 'Show', 'P: TPersistent');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrRbbClassArgOverloadTest);

end.
