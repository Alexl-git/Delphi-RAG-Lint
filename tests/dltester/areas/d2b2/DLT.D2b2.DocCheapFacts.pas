unit DLT.D2b2.DocCheapFacts;

/// <summary>The cheap fact group (Overrides / Overridden by / Implements / Overload k of n / abstract) in the managed block (run_doc_cheap_facts.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_cheap_facts.ps1 (13 checks -> 13 tests). Category d2b2.
/// Assertions are presence-based on each declaration's OWN block (never whole-file equality), as in the old runner.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Cheap doc facts of document --unit --apply.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocCheapFactsTest = class
  strict private
    FWork: string;
    FExit: Integer;
    FBase: string;
    FDerived: string;
    FGreeter: string;
    FLogS: string;
    FCombine: string;
  public
    /// <summary>Stages, indexes and documents the unit once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>document --unit exit 0.</summary>
    [Test] procedure DocumentExitsZero;
    /// <summary>TBase.DoPaint has a managed block.</summary>
    [Test] procedure BaseHasBlock;
    /// <summary>TBase.DoPaint has an abstract marker line.</summary>
    [Test] procedure BaseAbstractMarker;
    /// <summary>TBase.DoPaint Overridden by lists TDerived.DoPaint.</summary>
    [Test] procedure BaseOverriddenByDerived;
    /// <summary>TBase.DoPaint Overridden by lists TDerived2.DoPaint.</summary>
    [Test] procedure BaseOverriddenByDerived2;
    /// <summary>TDerived.DoPaint has a managed block.</summary>
    [Test] procedure DerivedHasBlock;
    /// <summary>TDerived.DoPaint Overrides TBase.DoPaint.</summary>
    [Test] procedure DerivedOverridesBase;
    /// <summary>TGreeter.Greet has a managed block.</summary>
    [Test] procedure GreeterHasBlock;
    /// <summary>TGreeter.Greet Implements IGreeter.Greet.</summary>
    [Test] procedure GreeterImplements;
    /// <summary>Log(const S) has a managed block.</summary>
    [Test] procedure LogHasBlock;
    /// <summary>Log(const S) is Overload 1 of 2.</summary>
    [Test] procedure LogOverloadOneOfTwo;
    /// <summary>Combine(A,B) has a managed block.</summary>
    [Test] procedure CombineHasBlock;
    /// <summary>Combine(A,B) is Overload 1 of 3.</summary>
    [Test] procedure CombineOverloadOneOfThree;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  FIXTURE = 'unit uCheapFacts;'#10'interface'#10'type'#10'  TBase = class'#10'  public'#10 +
    '    procedure DoPaint; virtual; abstract;'#10'  end;'#10'  TDerived = class(TBase)'#10'  public'#10 +
    '    procedure DoPaint; override;'#10'  end;'#10'  TDerived2 = class(TBase)'#10'  public'#10 +
    '    procedure DoPaint; override;'#10'  end;'#10'  IGreeter = interface'#10 +
    '    [''{A1B2C3D4-0001-4000-8000-000000000001}'']'#10'    function Greet: string;'#10'  end;'#10 +
    '  TGreeter = class(TInterfacedObject, IGreeter)'#10'  public'#10'    function Greet: string;'#10'  end;'#10 +
    '  TLogger = class'#10'  public'#10'    procedure Log(const S: string); overload;'#10 +
    '    procedure Log(const N: Integer); overload;'#10'  end;'#10'  TCalc = class'#10'  public'#10 +
    '    function Combine(A, B: Integer): Integer; overload;'#10 +
    '    function Combine(A, B, C: Integer): Integer; overload;'#10 +
    '    function Combine(const S: string): Integer; overload;'#10'  end;'#10'implementation'#10 +
    'procedure TDerived.DoPaint;'#10'begin'#10'end;'#10'procedure TDerived2.DoPaint;'#10'begin'#10'end;'#10 +
    'function TGreeter.Greet: string;'#10'begin'#10'  Result := ''hi'';'#10'end;'#10 +
    'procedure TLogger.Log(const S: string);'#10'begin'#10'end;'#10'procedure TLogger.Log(const N: Integer);'#10 +
    'begin'#10'end;'#10'function TCalc.Combine(A, B: Integer): Integer;'#10'begin'#10'  Result := A + B;'#10'end;'#10 +
    'function TCalc.Combine(A, B, C: Integer): Integer;'#10'begin'#10'  Result := A + B + C;'#10'end;'#10 +
    'function TCalc.Combine(const S: string): Integer;'#10'begin'#10'  Result := Length(S);'#10'end;'#10'end.'#10;
  BEGIN_MARK = '<!-- drag-lint:auto BEGIN -->';

// The Nth (1-based) line matching a pattern, then the /// run above it, para tags removed.
function BlockAboveNth(const pLines: TArray<string>; const pPattern: string; pOccurrence: Integer): string;
begin
  Result:= '';
  var Hit: Integer:= -1;
  var Seen: Integer:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], pPattern, [roIgnoreCase]) then
    begin
      Inc(Seen);
      if Seen = pOccurrence then
      begin
        Hit:= I;
        Break;
      end;
    end;
  if Hit < 0 then
    Exit;
  var J: Integer:= Hit - 1;
  while (J >= 0) and TRegEx.IsMatch(pLines[J], '^\s*///') do
  begin
    Result:= pLines[J] + (if Result = '' then '' else #10) + Result;
    Dec(J);
  end;
  Result:= TRegEx.Replace(Result, '</?para>', '');
end;

procedure TDLD2b2DocCheapFactsTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('d2b2cheapfacts', Dir);
  var UnitFile: string:= Dir + '\uCheapFacts.pas';
  var Db: string:= Dir + '\fx.sqlite';
  TD1.Put(UnitFile, FIXTURE);
  TD1.Spawn(['index', Dir, '--db', Db], FWork);
  FExit:= TD1.Spawn(['document', '--unit', UnitFile, '--db', Db, '--apply', '--no-backup'], FWork).ExitCode;
  var L: TArray<string>:= TD1.Lines(TD1.Get(UnitFile));
  FBase:= BlockAboveNth(L, '^\s*procedure DoPaint; virtual; abstract;\s*$', 1);
  FDerived:= BlockAboveNth(L, '^\s*procedure DoPaint; override;\s*$', 1);
  // occurrence 2: IGreeter's own declaration (no block) comes first in the file
  FGreeter:= BlockAboveNth(L, '^\s*function Greet: string;\s*$', 2);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: second occurrence, as in the old runner
  FLogS:= BlockAboveNth(L, '^\s*procedure Log\(const S: string\); overload;\s*$', 1);
  FCombine:= BlockAboveNth(L, '^\s*function Combine\(A, B: Integer\): Integer; overload;\s*$', 1);
end;

procedure TDLD2b2DocCheapFactsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocCheapFactsTest.DocumentExitsZero;
begin
  Assert.AreEqual(0, FExit, 'exit');
end;

procedure TDLD2b2DocCheapFactsTest.BaseHasBlock;
begin
  Assert.IsTrue(FBase.Contains(BEGIN_MARK), FBase);
end;

procedure TDLD2b2DocCheapFactsTest.BaseAbstractMarker;
begin
  Assert.IsTrue(TRegEx.IsMatch(FBase, '^\s*///\s*abstract\s*$', [roMultiLine, roIgnoreCase]), FBase);
end;

procedure TDLD2b2DocCheapFactsTest.BaseOverriddenByDerived;
begin
  Assert.IsTrue(TD1.M(FBase, 'Overridden by:.*TDerived\.DoPaint'), FBase);
end;

procedure TDLD2b2DocCheapFactsTest.BaseOverriddenByDerived2;
begin
  Assert.IsTrue(TD1.M(FBase, 'Overridden by:.*TDerived2\.DoPaint'), FBase);
end;

procedure TDLD2b2DocCheapFactsTest.DerivedHasBlock;
begin
  Assert.IsTrue(FDerived.Contains(BEGIN_MARK), FDerived);
end;

procedure TDLD2b2DocCheapFactsTest.DerivedOverridesBase;
begin
  Assert.IsTrue(TD1.M(FDerived, 'Overrides:.*TBase\.DoPaint'), FDerived);
end;

procedure TDLD2b2DocCheapFactsTest.GreeterHasBlock;
begin
  Assert.IsTrue(FGreeter.Contains(BEGIN_MARK), FGreeter);
end;

procedure TDLD2b2DocCheapFactsTest.GreeterImplements;
begin
  Assert.IsTrue(TD1.M(FGreeter, 'Implements:.*IGreeter\.Greet'), FGreeter);
end;

procedure TDLD2b2DocCheapFactsTest.LogHasBlock;
begin
  Assert.IsTrue(FLogS.Contains(BEGIN_MARK), FLogS);
end;

procedure TDLD2b2DocCheapFactsTest.LogOverloadOneOfTwo;
begin
  Assert.IsTrue(TD1.M(FLogS, 'Overload 1 of 2'), FLogS);
end;

procedure TDLD2b2DocCheapFactsTest.CombineHasBlock;
begin
  Assert.IsTrue(FCombine.Contains(BEGIN_MARK), FCombine);
end;

procedure TDLD2b2DocCheapFactsTest.CombineOverloadOneOfThree;
begin
  Assert.IsTrue(TD1.M(FCombine, 'Overload 1 of 3'), FCombine);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocCheapFactsTest);

end.
