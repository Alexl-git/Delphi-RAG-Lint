unit DRagLint.Diagnostics.TestUnits;

{ Is a unit a TEST unit? A rule about text that is typed twice, or compared exactly, judges product code: a test spells the
  expected text out at the check on purpose, and must not follow a constant of the code it tests. }

interface

/// <summary>Tells whether a source text is a unit of an automated test: it uses the DUnitX or DUnit framework unit, or it
/// declares a [TestFixture].</summary>
/// <param name="ASource">The whole source text.</param>
/// <returns>True for such a unit. The file name and the folder are not asked: a product unit may live under any name.</returns>
/// <remarks>Pure. Comments are not removed first; a comment that spells a whole uses clause would count.</remarks>
function IsTestSource(const ASource: string): Boolean;

implementation

uses
  System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  ;

const
  { cheap test before the pattern: every form of it holds this word }
  TEST_WORD = 'test';
  TEST_UNIT_RX = '(?im)^\s*\[TestFixture\b|^\s*uses\b[^;]*\b(DUnitX\.TestFramework|TestFramework|DUnitX\.Loggers\.\w+|TestInsight\.DUnitX?)\b';

function IsTestSource(const ASource: string): Boolean;
begin
  Result:= ContainsText(ASource, TEST_WORD) and TRegEx.IsMatch(ASource, TEST_UNIT_RX);
end;

end.
