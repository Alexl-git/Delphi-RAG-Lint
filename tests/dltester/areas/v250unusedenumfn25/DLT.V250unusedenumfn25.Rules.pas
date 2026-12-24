unit DLT.V250unusedenumfn25.Rules;

/// <summary>Tests of UNUSEDENUMFN25: a routine with an enum parameter and an Integer result does NOT silence the enum
/// (the unused values are still reported); a real ordinal use (Ord, Integer cast, Low/High, array[TEnum])
/// does. A set of TEnum type alone does not (changed by ENUMSET26, area v260enumset26).</summary>
/// <remarks>Fixtures are written into a scratch folder, indexed, and linted with `lint-all --rule`. Category v250unusedenumfn25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One fixture per ordinal-use shape.</summary>
  [TestFixture]
  [Category('v250unusedenumfn25')]
  TDLV250UnusedEnumFn25Test = class
  strict private
    FFx: TC4Fx;
    function Lint(const pName: string; const pEnumBody, pUse: TArray<string>): Integer;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>function F(K: TKind): Integer names no ordinal use: the two unused values are reported.</summary>
    [Test] procedure IntegerResultDoesNotSilenceEnum;
    /// <summary>Control: Ord(K) in a body silences the enum.</summary>
    [Test] procedure OrdSilences;
    /// <summary>Control: Integer(K) cast silences the enum.</summary>
    [Test] procedure IntegerCastSilences;
    /// <summary>Control: a type `array[TKind] of Integer` silences the enum.</summary>
    [Test] procedure ArrayIndexedByEnumSilences;
    /// <summary>Control: a const `array[TKind] of string` silences the enum.</summary>
    [Test] procedure ConstArrayIndexedByEnumSilences;
    /// <summary>A type `set of TKind` alone does not silence the enum: kB and kC are reported (ENUMSET26).</summary>
    [Test] procedure SetOfEnumDoesNotSilence;
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4as5.Common;

function CountLines(const pOut, pRule: string): Integer;
begin
  Result:= 0;
  for var L: string in pOut.Split([#10]) do
    if L.Contains(pRule) then Inc(Result);
end;

function TDLV250UnusedEnumFn25Test.Lint(const pName: string; const pEnumBody, pUse: TArray<string>): Integer;
begin
  var Lines: TArray<string>:= ['unit ' + pName + ';', 'interface', 'type', '  TKind = (kA, kB, kC);'] + pEnumBody
    + ['implementation'] + pUse + ['end.'];
  FFx.Put(pName + '\' + pName + '.pas', TT45.Ln(Lines));
  var Db: string:= FFx.P(pName + '.sqlite');
  var Ix: TDLProcResult:= TT45.Go(FFx, ['index', FFx.P(pName), '--db', Db]);
  Assert.AreEqual(0, Ix.ExitCode, 'index exits 0');
  var R: TDLProcResult:= TT45.Go(FFx, ['lint-all', '--db', Db, '--library-db', 'none', '--rule', 'unused-enum-value']);
  Result:= CountLines(R.StdOut, '] unused-enum-value:');
end;

procedure TDLV250UnusedEnumFn25Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v250unusedenumfn25');
end;

procedure TDLV250UnusedEnumFn25Test.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV250UnusedEnumFn25Test.IntegerResultDoesNotSilenceEnum;
begin
  Assert.AreEqual(2, Lint('enfn', ['function F(K: TKind): Integer;'],
    ['function F(K: TKind): Integer;', 'begin', '  Result:= 1;', '  if K = kA then Result:= 2;', 'end;']),
    'a signature naming Integer is not an ordinal use: kB and kC are still unused');
end;

procedure TDLV250UnusedEnumFn25Test.OrdSilences;
begin
  Assert.AreEqual(0, Lint('enord', ['function F(K: TKind): Integer;'],
    ['function F(K: TKind): Integer;', 'begin', '  Result:= Ord(K);', '  if K = kA then Inc(Result);', 'end;']));
end;

procedure TDLV250UnusedEnumFn25Test.IntegerCastSilences;
begin
  Assert.AreEqual(0, Lint('encast', ['function F(K: TKind): Integer;'],
    ['function F(K: TKind): Integer;', 'begin', '  Result:= Integer(K);', '  if K = kA then Inc(Result);', 'end;']));
end;

procedure TDLV250UnusedEnumFn25Test.ArrayIndexedByEnumSilences;
begin
  Assert.AreEqual(0, Lint('enarr', ['  TArr = array[TKind] of Integer;', 'procedure P(K: TKind);'],
    ['procedure P(K: TKind);', 'begin', '  if K = kA then Exit;', 'end;']));
end;

procedure TDLV250UnusedEnumFn25Test.ConstArrayIndexedByEnumSilences;
begin
  Assert.AreEqual(0, Lint('enconst', ['const', '  NAMES: array[TKind] of string = (''a'', ''b'', ''c'');', 'procedure P(K: TKind);'],
    ['procedure P(K: TKind);', 'begin', '  if K = kA then Exit;', 'end;']));
end;

procedure TDLV250UnusedEnumFn25Test.SetOfEnumDoesNotSilence;
begin
  Assert.AreEqual(2, Lint('enset', ['  TSet = set of TKind;', 'procedure P(K: TKind);'],
    ['procedure P(K: TKind);', 'begin', '  if K = kA then Exit;', 'end;']));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250UnusedEnumFn25Test);

end.
