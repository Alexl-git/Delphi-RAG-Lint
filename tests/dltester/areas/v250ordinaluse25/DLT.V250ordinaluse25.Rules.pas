unit DLT.V250ordinaluse25.Rules;

/// <summary>Tests of ORDINALUSE25. (1) unused-enum-value: `for K in TKind do` (iteration over the enum TYPE) is an ordinal
/// use of every member, like `for K := Low(TKind) to High(TKind)`; an enum with no iteration still reports its unused
/// members, and `for K in S` over a SET variable does not silence the enum. (2) repeated-else-if-condition guard: 'a' and 'A'
/// differ, CharInSet with different sets differ, CharInSet with the same set twice is reported.</summary>
/// <remarks>Fixtures are written into a scratch folder, indexed, and linted with `lint-all --rule`. Category v250ordinaluse25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One fixture per shape.</summary>
  [TestFixture]
  [Category('v250ordinaluse25')]
  TDLV250OrdinalUse25Test = class
  strict private
    FFx: TC4Fx;
    function Lint(const pName, pRule: string; const pLines: TArray<string>): Integer;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`for K in TKind do` silences the enum (RED on the base: 2 findings).</summary>
    [Test] procedure ForInOverEnumTypeSilences;
    /// <summary>Control: `for K := Low(TKind) to High(TKind) do` silences the enum.</summary>
    [Test] procedure ForLowHighSilences;
    /// <summary>Control: an enum with no iteration and unused members still fires.</summary>
    [Test] procedure NoIterationStillFires;
    /// <summary>Control: `for K in S` over a set variable (subrange set, so the set declaration is no ordinal use) does not silence kC.</summary>
    [Test] procedure ForInOverSetVariableDoesNotSilence;
    /// <summary>Control: `for var K: TKind in S` over a set variable names the enum type before `in`; kC still fires.</summary>
    [Test] procedure InlineTypedVarOverSetDoesNotSilence;
    /// <summary>`for var K: TKind in TKind do` iterates the type itself: silent.</summary>
    [Test] procedure InlineTypedVarOverEnumTypeSilences;
    /// <summary>'a' and 'A' differ: no finding.</summary>
    [Test] procedure ElseIfQuotedCaseDiffers;
    /// <summary>The same quoted literal twice: one finding.</summary>
    [Test] procedure ElseIfQuotedSameFires;
    /// <summary>CharInSet with different sets: no finding.</summary>
    [Test] procedure ElseIfCharInSetDifferentSets;
    /// <summary>CharInSet with the same set twice: one finding.</summary>
    [Test] procedure ElseIfCharInSetSameSetFires;
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4as5.Common;

const
  RULE_ENUM = 'unused-enum-value';
  RULE_ELSEIF = 'repeated-else-if-condition';

function CountLines(const pOut, pRule: string): Integer;
begin
  Result:= 0;
  for var L: string in pOut.Split([#10]) do
    if L.Contains('] ' + pRule + ':') then Inc(Result);
end;

function TDLV250OrdinalUse25Test.Lint(const pName, pRule: string; const pLines: TArray<string>): Integer;
begin
  FFx.Put(pName + '\' + pName + '.pas', TT45.Ln(pLines));
  var Db: string:= FFx.P(pName + '.sqlite');
  var Ix: TDLProcResult:= TT45.Go(FFx, ['index', FFx.P(pName), '--db', Db]);
  Assert.AreEqual(0, Ix.ExitCode, 'index exits 0');
  var R: TDLProcResult:= TT45.Go(FFx, ['lint-all', '--db', Db, '--library-db', 'none', '--rule', pRule]);
  Result:= CountLines(R.StdOut, pRule);
end;

procedure TDLV250OrdinalUse25Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v250ordinaluse25');
end;

procedure TDLV250OrdinalUse25Test.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV250OrdinalUse25Test.ForInOverEnumTypeSilences;
begin
  Assert.AreEqual(0, Lint('ouforin', RULE_ENUM, ['unit ouforin;', 'interface', 'type', '  TKind = (kA, kB, kC);', 'procedure P;',
    'implementation', 'procedure P;', 'var K: TKind;', 'begin', '  for K in TKind do', '    if K = kA then Exit;', 'end;', 'end.']),
    'iteration over the enum type reaches kB and kC');
end;

procedure TDLV250OrdinalUse25Test.ForLowHighSilences;
begin
  Assert.AreEqual(0, Lint('oulowhigh', RULE_ENUM, ['unit oulowhigh;', 'interface', 'type', '  TKind = (kA, kB, kC);', 'procedure P;',
    'implementation', 'procedure P;', 'var K: TKind;', 'begin', '  for K:= Low(TKind) to High(TKind) do', '    if K = kA then Exit;', 'end;', 'end.']));
end;

procedure TDLV250OrdinalUse25Test.NoIterationStillFires;
begin
  Assert.AreEqual(2, Lint('ounoiter', RULE_ENUM, ['unit ounoiter;', 'interface', 'type', '  TKind = (kA, kB, kC);', 'procedure P;',
    'implementation', 'procedure P;', 'var K: TKind;', 'begin', '  K:= kA;', '  if K = kA then Exit;', 'end;', 'end.']));
end;

procedure TDLV250OrdinalUse25Test.ForInOverSetVariableDoesNotSilence;
begin
  Assert.AreEqual(1, Lint('ouset', RULE_ENUM, ['unit ouset;', 'interface', 'type', '  TKind = (kA, kB, kC);', '  TKinds = set of kA..kB;',
    'procedure P(const S: TKinds);', 'implementation', 'procedure P(const S: TKinds);', 'var K: TKind;', 'begin', '  for K in S do',
    '    if K = kA then Exit;', 'end;', 'end.']), 'kC is still unused: the loop runs over a set variable, not the enum type');
end;

procedure TDLV250OrdinalUse25Test.InlineTypedVarOverSetDoesNotSilence;
begin
  Assert.AreEqual(1, Lint('ouvarset', RULE_ENUM, ['unit ouvarset;', 'interface', 'type', '  TKind = (kA, kB, kC);', '  TKinds = set of kA..kB;',
    'procedure P(const S: TKinds);', 'implementation', 'procedure P(const S: TKinds);', 'begin', '  for var K: TKind in S do',
    '    if (K = kA) or (K = kB) then Exit;', 'end;', 'end.']), 'kC is still unused: TKind before `in` is the type of K, not what the loop runs over');
end;

procedure TDLV250OrdinalUse25Test.InlineTypedVarOverEnumTypeSilences;
begin
  Assert.AreEqual(0, Lint('ouvarenum', RULE_ENUM, ['unit ouvarenum;', 'interface', 'type', '  TKind = (kA, kB, kC);', 'procedure P;',
    'implementation', 'procedure P;', 'begin', '  for var K: TKind in TKind do', '    if K = kA then Exit;', 'end;', 'end.']));
end;

procedure TDLV250OrdinalUse25Test.ElseIfQuotedCaseDiffers;
begin
  Assert.AreEqual(0, Lint('ouq1', RULE_ELSEIF, ['unit ouq1;', 'interface', 'function F(C: Char): Integer;', 'implementation',
    'function F(C: Char): Integer;', 'begin', '  if C = ''a'' then Result:= 1', '  else if C = ''A'' then Result:= 2',
    '  else Result:= 0;', 'end;', 'end.']));
end;

procedure TDLV250OrdinalUse25Test.ElseIfQuotedSameFires;
begin
  Assert.AreEqual(1, Lint('ouq2', RULE_ELSEIF, ['unit ouq2;', 'interface', 'function F(C: Char): Integer;', 'implementation',
    'function F(C: Char): Integer;', 'begin', '  if C = ''a'' then Result:= 1', '  else if C = ''a'' then Result:= 2',
    '  else Result:= 0;', 'end;', 'end.']));
end;

procedure TDLV250OrdinalUse25Test.ElseIfCharInSetDifferentSets;
begin
  Assert.AreEqual(0, Lint('ouc1', RULE_ELSEIF, ['unit ouc1;', 'interface', 'function F(C: Char): Integer;', 'implementation',
    'function F(C: Char): Integer;', 'begin', '  if CharInSet(C, [''a''..''c'']) then Result:= 1',
    '  else if CharInSet(C, [''d''..''f'']) then Result:= 2', '  else Result:= 0;', 'end;', 'end.']));
end;

procedure TDLV250OrdinalUse25Test.ElseIfCharInSetSameSetFires;
begin
  Assert.AreEqual(1, Lint('ouc2', RULE_ELSEIF, ['unit ouc2;', 'interface', 'function F(C: Char): Integer;', 'implementation',
    'function F(C: Char): Integer;', 'begin', '  if CharInSet(C, [''a''..''c'']) then Result:= 1',
    '  else if CharInSet(C, [''a''..''c'']) then Result:= 2', '  else Result:= 0;', 'end;', 'end.']));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OrdinalUse25Test);

end.
