unit DLT.CR.OverloadArity;

/// <summary>Call-site argument count decides between overloads: the matching-arity overload
/// binds CERTAIN (never the enclosing overload itself), multi-line argument lists count right,
/// same-arity overloads that differ by type stay uncertain, and a default parameter still
/// accepts the shorter call.</summary>
/// <remarks>Twin of tests\callresolve\run_overload_arity.ps1 (11 checks -> 11 tests, same
/// expectations and fixture; the old runner read the DB through DlSqlite, the twin through
/// `sql --json`, the arity of a signature is computed by the same algorithm). Category
/// callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One resolved call edge of the fixture.</summary>
  TArityEdge = record
    /// <summary>Enclosing routine name.</summary>
    From: string;
    /// <summary>Parameter count of the enclosing routine.</summary>
    FromArity: Integer;
    /// <summary>Callee name at the site.</summary>
    Callee: string;
    /// <summary>Edge confidence.</summary>
    Conf: string;
    /// <summary>Parameter count of the target routine.</summary>
    TargetArity: Integer;
  end;

  /// <summary>run_overload_arity.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrOverloadArityTest = class
  strict private
    FWork: string;
    FEdges: TArray<TArityEdge>;
    FNoEdge: Integer;
    FNoEdgeNames: string;
    class function Arity(const pSig: string): Integer; static;
    function ByArity(pFromArity: Integer; const pCallee: string; out pEdge: TArityEdge): Boolean;
    function ByName(const pFrom, pCallee: string; out pEdge: TArityEdge): Boolean;
  public
    /// <summary>Indexes the inline fixture and reads every call edge once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Pick/1 body calling Pick(A,'') binds the 2-arg overload.</summary>
    [Test] procedure Pick1BindsTwoArg;
    /// <summary>... and it is CERTAIN, not ambiguous.</summary>
    [Test] procedure Pick1Certain;
    /// <summary>Pick/2 body calling Pick(A,B,'') binds the 3-arg overload.</summary>
    [Test] procedure Pick2BindsThreeArg;
    /// <summary>... and it is CERTAIN.</summary>
    [Test] procedure Pick2Certain;
    /// <summary>Pick/1 does not resolve its call to ITSELF.</summary>
    [Test] procedure Pick1NotSelf;
    /// <summary>Pick/2 does not resolve its call to ITSELF.</summary>
    [Test] procedure Pick2NotSelf;
    /// <summary>Drive calling Pick('x') binds the 1-arg overload.</summary>
    [Test] procedure DriveBindsOneArg;
    /// <summary>A call whose arguments span 3 lines is counted as 3 args.</summary>
    [Test] procedure MultilineCountsThree;
    /// <summary>Same-arity overloads differing only by type stay uncertain.</summary>
    [Test] procedure SameArityStaysUncertain;
    /// <summary>A default parameter still accepts the shorter call.</summary>
    [Test] procedure DefaultParameterAcceptsShorter;
    /// <summary>No Pick/Blend/Fill call site lost its edge entirely.</summary>
    [Test] procedure NoCallSiteLostItsEdge;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

class function TDLCrOverloadArityTest.Arity(const pSig: string): Integer;
begin
  Result:= 0;
  if pSig = '' then
    Exit;
  var D: Integer:= 0;
  var Inner: string:= '';
  for var Ch: Char in pSig do
  begin
    if Ch = '(' then
    begin
      Inc(D);
      if D = 1 then
        Continue;
    end
    else if Ch = ')' then
    begin
      Dec(D);
      if D = 0 then
        Break;
    end;
    if D >= 1 then
      Inner:= Inner + Ch;  // dl:ok concat-in-loop@a7b1 -- REVIEWED 2026-12-03 DTEST1a-3: short test-side string, a handful of iterations
  end;
  Inner:= Trim(Inner);
  if Inner = '' then
    Exit;
  for var Grp: string in Inner.Split([';']) do
  begin
    var Names: string:= Trim(Grp.Split([':'])[0]);
    for var Prefix: string in ['const ', 'var ', 'out '] do
      if Names.StartsWith(Prefix, True) then
        Names:= Trim(Names.Substring(Length(Prefix)));
    for var One: string in Names.Split([',']) do
      if Trim(One) <> '' then
        Inc(Result);
  end;
end;

procedure TDLCrOverloadArityTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('overloadarity');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'arity.pas'), '''
      unit arity;

      interface

      function Pick(const A: string): string; overload;
      function Pick(const A: string; const B: string): string; overload;
      function Pick(const A, B, C: string): string; overload;

      function Blend(const A: string): string; overload;
      function Blend(const A: Integer): string; overload;

      function Fill(const A: string; const B: Integer = 0): string;

      procedure Drive;
      procedure DriveMultiline;

      implementation

      function Pick(const A: string): string;
      begin
        Result := Pick(A, '');
      end;

      function Pick(const A: string; const B: string): string;
      begin
        Result := Pick(A, B, '');
      end;

      function Pick(const A, B, C: string): string;
      begin
        Result := A + B + C;
      end;

      function Blend(const A: string): string;
      begin
        Result := A;
      end;

      function Blend(const A: Integer): string;
      begin
        Result := IntToStr(A);
      end;

      function Fill(const A: string; const B: Integer = 0): string;
      begin
        Result := A;
      end;

      procedure Drive;
      begin
        Pick('x');
        Fill('y');
        Blend(Trim('z'));
      end;

      procedure DriveMultiline;
      begin
        Pick('a',
             'b',
             'c');
      end;

      end.
      ''');
  var Db: string:= TPath.Combine(FWork, 'arity.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db, '--quiet'], FWork);
  var R: TDLSqlResult:= TCR.Sql(Db, FWork,
    'SELECT enc.name AS enc, coalesce(enc.signature, '''') AS esig, r.name_text AS callee, ce.confidence AS conf, ' +
    'coalesce(tgt.signature, '''') AS tsig FROM refs r JOIN call_edges ce ON ce.ref_id = r.id ' +
    'JOIN symbols enc ON enc.id = r.enclosing_symbol_id JOIN symbols tgt ON tgt.id = ce.target_symbol_id WHERE r.kind = ''call''');
  for var I: Integer:= 0 to R.RowCount - 1 do
  begin
    var E: TArityEdge;
    E.From:= R.Cell(I, 'enc');
    E.FromArity:= Arity(R.Cell(I, 'esig'));
    E.Callee:= R.Cell(I, 'callee');
    E.Conf:= R.Cell(I, 'conf');
    E.TargetArity:= Arity(R.Cell(I, 'tsig'));
    FEdges:= FEdges + [E];
  end;
  var N: TDLSqlResult:= TCR.Sql(Db, FWork,
    'SELECT r.name_text AS n FROM refs r LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'WHERE r.kind = ''call'' AND ce.ref_id IS NULL AND r.name_text IN (''Pick'', ''Blend'', ''Fill'')');
  FNoEdge:= N.RowCount;
  FNoEdgeNames:= '';
  for var I: Integer:= 0 to N.RowCount - 1 do
    FNoEdgeNames:= FNoEdgeNames + N.Cell(I, 'n') + ',';
end;

procedure TDLCrOverloadArityTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrOverloadArityTest.ByArity(pFromArity: Integer; const pCallee: string; out pEdge: TArityEdge): Boolean;
begin
  for var E: TArityEdge in FEdges do
    if (E.FromArity = pFromArity) and (E.Callee = pCallee) then
    begin
      pEdge:= E;
      Exit(True);
    end;
  pEdge:= Default(TArityEdge);
  Result:= False;
end;

function TDLCrOverloadArityTest.ByName(const pFrom, pCallee: string; out pEdge: TArityEdge): Boolean;
begin
  for var E: TArityEdge in FEdges do
    if (E.From = pFrom) and (E.Callee = pCallee) then
    begin
      pEdge:= E;
      Exit(True);
    end;
  pEdge:= Default(TArityEdge);
  Result:= False;
end;

procedure TDLCrOverloadArityTest.Pick1BindsTwoArg;
begin
  var E: TArityEdge;
  Assert.IsTrue(ByArity(1, 'Pick', E) and (E.TargetArity = 2), 'target arity=' + IntToStr(E.TargetArity));
end;

procedure TDLCrOverloadArityTest.Pick1Certain;
begin
  var E: TArityEdge;
  Assert.IsTrue(ByArity(1, 'Pick', E) and (E.Conf = 'certain'), 'conf=' + E.Conf);
end;

procedure TDLCrOverloadArityTest.Pick2BindsThreeArg;
begin
  var E: TArityEdge;
  Assert.IsTrue(ByArity(2, 'Pick', E) and (E.TargetArity = 3), 'target arity=' + IntToStr(E.TargetArity));  // dl:ok magic-literal@80d8 -- REVIEWED 2026-12-03 DTEST1a: expected overload arity from the old runner
end;

procedure TDLCrOverloadArityTest.Pick2Certain;
begin
  var E: TArityEdge;
  Assert.IsTrue(ByArity(2, 'Pick', E) and (E.Conf = 'certain'), 'conf=' + E.Conf);
end;

procedure TDLCrOverloadArityTest.Pick1NotSelf;
begin
  var E: TArityEdge;
  Assert.IsTrue(ByArity(1, 'Pick', E) and (E.TargetArity <> 1), 'target arity=' + IntToStr(E.TargetArity));
end;

procedure TDLCrOverloadArityTest.Pick2NotSelf;
begin
  var E: TArityEdge;
  Assert.IsTrue(ByArity(2, 'Pick', E) and (E.TargetArity <> 2), 'target arity=' + IntToStr(E.TargetArity));
end;

procedure TDLCrOverloadArityTest.DriveBindsOneArg;
begin
  var E: TArityEdge;
  Assert.IsTrue(ByName('Drive', 'Pick', E) and (E.TargetArity = 1), 'target arity=' + IntToStr(E.TargetArity));
end;

procedure TDLCrOverloadArityTest.MultilineCountsThree;
begin
  var E: TArityEdge;
  Assert.IsTrue(ByName('DriveMultiline', 'Pick', E) and (E.TargetArity = 3), 'target arity=' + IntToStr(E.TargetArity));  // dl:ok magic-literal@21b2 -- REVIEWED 2026-12-03 DTEST1a: expected overload arity from the old runner
end;

procedure TDLCrOverloadArityTest.SameArityStaysUncertain;
begin
  var E: TArityEdge;
  Assert.IsTrue(not ByName('Drive', 'Blend', E) or (E.Conf <> 'certain'), 'conf=' + E.Conf);
end;

procedure TDLCrOverloadArityTest.DefaultParameterAcceptsShorter;
begin
  var E: TArityEdge;
  Assert.IsTrue(ByName('Drive', 'Fill', E) and (E.TargetArity = 2), 'Fill(A, B=0) called with 1 arg; target arity=' + IntToStr(E.TargetArity));
end;

procedure TDLCrOverloadArityTest.NoCallSiteLostItsEdge;
begin
  Assert.AreEqual(0, FNoEdge, 'unresolved=' + FNoEdgeNames);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrOverloadArityTest);

end.
