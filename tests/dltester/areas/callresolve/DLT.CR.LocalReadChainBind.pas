unit DLT.CR.LocalReadChainBind;

/// <summary>Reads of locals / parameters bind, and member chains over array locals, array
/// fields, TArray alias parameters, pointer dereferences and subscripts with a blank bind the
/// member of the element type; undeclared names stay unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_local_read_chain_bind.ps1 (24 checks -> 24 tests, same
/// expectations; fixture fixtures\localread\uLocalRead.pas). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_local_read_chain_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrLocalReadChainBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FLines: TArray<string>;
    FIndexExit: Integer;
    function LineOf(const pNeedle: string): Integer;
    function BoundTo(pLine: Integer; const pKind, pName, pRcv: string): string;
    procedure Expect(const pNeedle, pKind, pName, pRcv, pWant: string);
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>Every fixture statement is located.</summary>
    [Test] procedure FixtureStatementsLocated;
    /// <summary>PC1: read of a parameter binds.</summary>
    [Test] procedure PC1ParameterRead;
    /// <summary>PC2: read of a local binds.</summary>
    [Test] procedure PC2LocalRead;
    /// <summary>PC3a: base R of R.K := v is a READ ref and binds.</summary>
    [Test] procedure PC3aBaseRead;
    /// <summary>PC3b: R.K binds TRec.K.</summary>
    [Test] procedure PC3bMemberK;
    /// <summary>PC3c: RHS local read binds.</summary>
    [Test] procedure PC3cRhsRead;
    /// <summary>C1a: base A of A[0].K binds.</summary>
    [Test] procedure C1aBase;
    /// <summary>C1b: A[0].K binds TRec.K (array local).</summary>
    [Test] procedure C1bArrayLocal;
    /// <summary>C2a: A[0].Inner binds TRec.Inner.</summary>
    [Test] procedure C2aInner;
    /// <summary>C2b: A[0].Inner.K binds TInner.K.</summary>
    [Test] procedure C2bInnerK;
    /// <summary>C3: R.Arr[1].K binds TInner.K (array field).</summary>
    [Test] procedure C3ArrayField;
    /// <summary>C4: pM[X].Sev binds TMsg.Sev (TArray alias parameter).</summary>
    [Test] procedure C4TArrayAliasParam;
    /// <summary>C5: D[1].K binds TRec.K (array-of-T alias).</summary>
    [Test] procedure C5ArrayAlias;
    /// <summary>C6a: base P of P^.K binds.</summary>
    [Test] procedure C6aDerefBase;
    /// <summary>C6b: P^.K binds TInner.K (explicit dereference).</summary>
    [Test] procedure C6bExplicitDeref;
    /// <summary>C7: p.K binds TInner.K (implicit dereference).</summary>
    [Test] procedure C7ImplicitDeref;
    /// <summary>C8: P^.Ping is a call on TInner.Ping, not the enclosing TFix.Ping.</summary>
    [Test] procedure C8DerefCall;
    /// <summary>C9: A [1].K (blank before the subscript) binds TRec.K.</summary>
    [Test] procedure C9BlankBeforeSubscript;
    /// <summary>C10a: base R of R.Inner.K := 6 is a READ ref and binds.</summary>
    [Test] procedure C10aBase;
    /// <summary>C10b: R.Inner binds TRec.Inner.</summary>
    [Test] procedure C10bInner;
    /// <summary>C10c: leaf K of R.Inner.K binds TInner.K.</summary>
    [Test] procedure C10cLeaf;
    /// <summary>NEG1: Undecl[0].K stays unbound.</summary>
    [Test] procedure Neg1UndeclaredSubscript;
    /// <summary>NEG2: a read of an undeclared name stays unbound.</summary>
    [Test] procedure Neg2UndeclaredRead;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.WorkDir;

const
  RUN = 'uLocalRead.TFix.Run';

procedure TDLCrLocalReadChainBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('localread', ['localread\uLocalRead.pas'], Src);
  FDb:= TPath.Combine(FWork, 'localread.sqlite');
  FLines:= TFile.ReadAllText(TPath.Combine(Src, 'uLocalRead.pas')).Replace(#13#10, #10).Split([#10]);
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
end;

procedure TDLCrLocalReadChainBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrLocalReadChainBindTest.LineOf(const pNeedle: string): Integer;
begin
  for Result:= 1 to Length(FLines) do
    if Trim(FLines[Result - 1]) = pNeedle then
      Exit;
  Result:= -1;
end;

function TDLCrLocalReadChainBindTest.BoundTo(pLine: Integer; const pKind, pName, pRcv: string): string;
begin
  var Rc: string:= if pRcv = '' then 'r.receiver_text IS NULL' else 'r.receiver_text = ''' + pRcv + '''';
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT coalesce(s.qualified_name, '''') AS q FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''' + pKind + ''' AND r.start_line = ' + IntToStr(pLine) + ' AND r.name_text = ''' + pName + ''' AND ' + Rc);
  Result:= if R.RowCount <> 1 then '<' + IntToStr(R.RowCount) + ' refs>' else R.Cell(0, 'q');
end;

procedure TDLCrLocalReadChainBindTest.Expect(const pNeedle, pKind, pName, pRcv, pWant: string);
begin
  Assert.AreEqual(pWant, BoundTo(LineOf(pNeedle), pKind, pName, pRcv), pName + ' at ' + pNeedle);
end;

procedure TDLCrLocalReadChainBindTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrLocalReadChainBindTest.FixtureStatementsLocated;
begin
  for var S: string in ['X := pA;', 'Y := X;', 'R.K := Y;', 'A[0].K := 2;', 'Use(A[0].Inner.K);', 'R.Arr[1].K := 3;',
    'Use(pM[X].Sev);', 'Use(D[1].K);', 'P^.K := 4;', 'Use(p.K);', 'P^.Ping;', 'A [1].K := 5;', 'R.Inner.K := 6;',
    'Use(Undecl[0].K);', 'Use(Undecl);'] do
    Assert.AreNotEqual(-1, LineOf(S), 'statement not found: ' + S);
end;

procedure TDLCrLocalReadChainBindTest.PC1ParameterRead;
begin
  Expect('X := pA;', 'read', 'pA', '', RUN + '.pA');
end;

procedure TDLCrLocalReadChainBindTest.PC2LocalRead;
begin
  Expect('Y := X;', 'read', 'X', '', RUN + '.X');
end;

procedure TDLCrLocalReadChainBindTest.PC3aBaseRead;
begin
  Expect('R.K := Y;', 'read', 'R', '', RUN + '.R');
end;

procedure TDLCrLocalReadChainBindTest.PC3bMemberK;
begin
  Expect('R.K := Y;', 'member-access', 'K', 'R', 'uLocalRead.TRec.K');
end;

procedure TDLCrLocalReadChainBindTest.PC3cRhsRead;
begin
  Expect('R.K := Y;', 'read', 'Y', '', RUN + '.Y');
end;

procedure TDLCrLocalReadChainBindTest.C1aBase;
begin
  Expect('A[0].K := 2;', 'read', 'A', '', RUN + '.A');
end;

procedure TDLCrLocalReadChainBindTest.C1bArrayLocal;
begin
  Expect('A[0].K := 2;', 'member-access', 'K', 'A[0]', 'uLocalRead.TRec.K');
end;

procedure TDLCrLocalReadChainBindTest.C2aInner;
begin
  Expect('Use(A[0].Inner.K);', 'member-access', 'Inner', 'A[0]', 'uLocalRead.TRec.Inner');
end;

procedure TDLCrLocalReadChainBindTest.C2bInnerK;
begin
  Expect('Use(A[0].Inner.K);', 'member-access', 'K', 'A[0].Inner', 'uLocalRead.TInner.K');
end;

procedure TDLCrLocalReadChainBindTest.C3ArrayField;
begin
  Expect('R.Arr[1].K := 3;', 'member-access', 'K', 'R.Arr[1]', 'uLocalRead.TInner.K');
end;

procedure TDLCrLocalReadChainBindTest.C4TArrayAliasParam;
begin
  Expect('Use(pM[X].Sev);', 'member-access', 'Sev', 'pM[X]', 'uLocalRead.TMsg.Sev');
end;

procedure TDLCrLocalReadChainBindTest.C5ArrayAlias;
begin
  Expect('Use(D[1].K);', 'member-access', 'K', 'D[1]', 'uLocalRead.TRec.K');
end;

procedure TDLCrLocalReadChainBindTest.C6aDerefBase;
begin
  Expect('P^.K := 4;', 'read', 'P', '', RUN + '.P');
end;

procedure TDLCrLocalReadChainBindTest.C6bExplicitDeref;
begin
  Expect('P^.K := 4;', 'member-access', 'K', 'P^', 'uLocalRead.TInner.K');
end;

procedure TDLCrLocalReadChainBindTest.C7ImplicitDeref;
begin
  Expect('Use(p.K);', 'member-access', 'K', 'p', 'uLocalRead.TInner.K');
end;

procedure TDLCrLocalReadChainBindTest.C8DerefCall;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT s.qualified_name AS q FROM call_edges ce JOIN refs r ON r.id = ce.ref_id ' +
    'JOIN symbols s ON s.id = ce.target_symbol_id WHERE r.start_line = ' + IntToStr(LineOf('P^.Ping;')) + ' AND r.name_text = ''Ping''');
  var Targets: TArray<string>;
  for var I: Integer:= 0 to R.RowCount - 1 do
    Targets:= Targets + [R.Cell(I, 'q')];
  Assert.AreEqual('uLocalRead.TInner.Ping', string.Join(',', Targets), 'call targets');
end;

procedure TDLCrLocalReadChainBindTest.C9BlankBeforeSubscript;
begin
  Expect('A [1].K := 5;', 'member-access', 'K', 'A[1]', 'uLocalRead.TRec.K');
end;

procedure TDLCrLocalReadChainBindTest.C10aBase;
begin
  Expect('R.Inner.K := 6;', 'read', 'R', '', RUN + '.R');
end;

procedure TDLCrLocalReadChainBindTest.C10bInner;
begin
  Expect('R.Inner.K := 6;', 'member-access', 'Inner', 'R', 'uLocalRead.TRec.Inner');
end;

procedure TDLCrLocalReadChainBindTest.C10cLeaf;
begin
  Expect('R.Inner.K := 6;', 'member-access', 'K', 'R.Inner', 'uLocalRead.TInner.K');
end;

procedure TDLCrLocalReadChainBindTest.Neg1UndeclaredSubscript;
begin
  Expect('Use(Undecl[0].K);', 'member-access', 'K', 'Undecl[0]', '');
end;

procedure TDLCrLocalReadChainBindTest.Neg2UndeclaredRead;
begin
  Expect('Use(Undecl);', 'read', 'Undecl', '', '');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrLocalReadChainBindTest);

end.
