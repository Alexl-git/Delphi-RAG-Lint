unit DLT.V319fixes.CaseElse;

/// <summary>2.19: `case K of 1: if A then if B then X; else Y; end`. The `;` closes both ifs, so the else is the one of the case. The
/// grammar gives it to the first if; no rule and no fix may follow it there.</summary>
/// <remarks>Category v319fixes. Each unit is checked in two spellings with the same meaning: as above, and with begin..end round the arm,
/// which the grammar reads right. A rule says the same about both.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One routine with one case; `lint-all` with one rule.</summary>
  [TestFixture]
  [Category('v319fixes')]
  TDLV319CaseElse = class
  strict private
    FFx: TC4Fx;
    FLog: string;
    class function UnitOf(const pSelector, pFirst, pSecond, pThen, pElse: string; pBracket: Boolean): string;
    procedure Index(const pPage: string);
    procedure LintAll(const pRule: string; const pMore: TArray<string>);
    function Hits(const pRule, pPage: string): Integer;
  public
    /// <summary>A private work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A rule reports as many places in both spellings.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pFirst">The condition of the outer if.</param>
    /// <param name="pSecond">The one of the inner if.</param>
    /// <param name="pThen">The statement of the inner if.</param>
    /// <param name="pElse">The else part of the case.</param>
    [Test]
    [TestCase('case-without-else', 'case-without-else|pA|pB|Foo(1)|Foo(2);', '|')]
    [TestCase('case-without-else, empty', 'case-without-else|pA|pB|Foo(1)|', '|')]
    [TestCase('exhaustive-enum-case', 'exhaustive-enum-case|pA|pB|Foo(1)|Foo(2);', '|')]
    [TestCase('empty-conditional', 'empty-conditional|pA|pB|Foo(1)|', '|')]
    [TestCase('empty-case-branch', 'empty-case-branch|pA|pB|Foo(1)|Foo(2); Foo(3);', '|')]
    [TestCase('negated-condition-with-else', 'negated-condition-with-else|not pA|pB|Foo(1)|Foo(2);', '|')]
    [TestCase('nil-then-used', 'nil-then-used|pObj <> nil|pB|Foo(1)|pObj.Level := 1;', '|')]
    [TestCase('missing-begin-end', 'missing-begin-end|pA|pB|if pN = 3 then~Foo(1)|Foo(2);', '|')]
    [TestCase('syntax-error', 'syntax-error|pA|pB|Foo(1)|Foo(2); Foo(3);', '|')]
    procedure SameInBothSpellings(const pRule, pFirst, pSecond, pThen, pElse: string);
    /// <summary>The same rules still speak when the else is the one of the if.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pBody">The statements of the routine; `~` stands for a line break.</param>
    [Test]
    [TestCase('case-without-else', 'case-without-else|case pN of~1: Foo(1);~2: if pA then Foo(2) else Foo(3);~end;', '|')]
    [TestCase('exhaustive-enum-case', 'exhaustive-enum-case|case pKind of~kOne: if pA then Foo(2) else Foo(3);~end;', '|')]
    [TestCase('empty-conditional', 'empty-conditional|if pA then~Foo(1)~else~begin~end;', '|')]
    [TestCase('empty-case-branch', 'empty-case-branch|case pN of~1: Foo(1);~2: ;~end;', '|')]
    [TestCase('negated-condition-with-else', 'negated-condition-with-else|if not pA then~Foo(1)~else~Foo(2);', '|')]
    [TestCase('nil-then-used', 'nil-then-used|if pObj <> nil then~Foo(1)~else~pObj.Level := 1;', '|')]
    [TestCase('syntax-error', 'syntax-error|case pN of~1: Foo(1);~2 Foo(2);~end;', '|')]
    procedure StillReported(const pRule, pBody: string);
    /// <summary>The fix that swaps the branches of a negated if leaves the code alone: the other branch belongs to the case.</summary>
    [Test] procedure SwapOfBranches_LeavesTheCaseAlone;
  end;

implementation

uses
  System.SysUtils;

const
  EOL = #13#10;
  SOURCE = 'uS.pas';
  DB = 'a.sqlite';

procedure TDLV319CaseElse.Setup;
begin
  FFx := TC4Fx.Create('v319fixesc');
end;

procedure TDLV319CaseElse.TearDown;
begin
  FreeAndNil(FFx);
end;

{ pSelector is pN with the label 1 or pKind with the label kOne; pElse: the statements of the else part of the case. }
class function TDLV319CaseElse.UnitOf(const pSelector, pFirst, pSecond, pThen, pElse: string; pBracket: Boolean): string;
const
  CASE_PAGE = '  case %0:s of~    %1:s:~      %2:sif %3:s then~        if %4:s then~          %5:s;%6:s~  else~    %7:s~  end;';
begin
  Result := Format(CASE_PAGE, [pSelector, if pSelector = 'pN' then '1' else 'kOne', if pBracket then 'begin ' else '', pFirst, pSecond, pThen,
    if pBracket then ' end;' else '', pElse]);
end;

procedure TDLV319CaseElse.Index(const pPage: string);
const
  HEADING = 'procedure Run(pKind: TKind; pN: Integer; pA, pB: Boolean; pObj: TBox);~';
begin
  FFx.Put(SOURCE, ('unit uS;~interface~type~  TKind = (kOne, kTwo, kThree);~  TBox = class~    Level: Integer;~  end;~procedure Foo(pX: Integer);~' + HEADING +
    'implementation~procedure Foo(pX: Integer);~begin~  Writeln(pX);~end;~' + HEADING + 'begin~' + pPage + '~end;~end.~').Replace('~', EOL));
  var Indexed: TC4Res := FFx.Run(['index', FFx.P(SOURCE), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, Indexed.Code, Indexed.Out);
end;

procedure TDLV319CaseElse.LintAll(const pRule: string; const pMore: TArray<string>);
begin
  var Args: TArray<string> := ['lint-all', '--db', FFx.P(DB), '--library-db', 'none', '--rule', pRule, '--enable', pRule];
  Args := Args + pMore;
  FLog := FFx.Run(Args).Out;
end;

function TDLV319CaseElse.Hits(const pRule, pPage: string): Integer;
begin
  Index(pPage);
  LintAll(pRule, ['--json']);
  Result := Length(FLog.Split(['"start_line"'])) - 1;
end;

procedure TDLV319CaseElse.SameInBothSpellings(const pRule, pFirst, pSecond, pThen, pElse: string);
begin
  { case-without-else judges literal labels, exhaustive-enum-case an enumeration }
  for var Selector: string in ['pN', 'pKind'] do
  begin
    var Right: Integer := Hits(pRule, UnitOf(Selector, pFirst, pSecond, pThen, pElse, True));
    Assert.AreEqual(Right, Hits(pRule, UnitOf(Selector, pFirst, pSecond, pThen, pElse, False)), FLog);
  end;
end;

procedure TDLV319CaseElse.StillReported(const pRule, pBody: string);
begin
  Assert.IsTrue(Hits(pRule, pBody) > 0, FLog);
end;

procedure TDLV319CaseElse.SwapOfBranches_LeavesTheCaseAlone;
const
  RULE = 'negated-condition-with-else';
  FIX: TArray<string> = ['--fix', '--fix-rule', RULE, '--no-backup', '--no-compile-gate', '--apply'];
begin
  Index(UnitOf('pN', 'not pA', 'pB', 'Foo(1)', 'Foo(2);', False));
  var Before: string := FFx.Text(SOURCE);
  LintAll(RULE, FIX);
  Assert.AreEqual(Before, FFx.Text(SOURCE), FLog);
  Index('  if not pA then~    Foo(1)~  else~    Foo(2);');
  LintAll(RULE, FIX);
  Assert.Contains(FFx.Text(SOURCE), '  if pA then' + EOL + '    Foo(2)' + EOL + '  else' + EOL + '    Foo(1);', FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV319CaseElse);

end.
