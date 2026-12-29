unit DLT.V312tails.NewUses;

/// <summary>A repair that calls a routine of another unit names that unit, also in a file that has no uses clause yet.</summary>
/// <remarks>The repair of manual-inrange writes InRange, which is in System.Math. Fixtures are written by the test, nothing is compiled.
/// Category v312tails.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Where the unit name goes.</summary>
  [TestFixture]
  [Category('v312tails')]
  TDLTV312tailsNewUsesTest = class
  strict private
    FWork: string;
    /// <summary>Writes the file, repairs it with the rules and gives its text back, lines joined by '|'.</summary>
    function Repaired(const pName, pText, pRules: string): string;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A file without a uses clause gets one below its heading; one with a clause gets the name into it.</summary>
    /// <param name="pName">The file.</param>
    /// <param name="pHead">What stands before the routine.</param>
    /// <param name="pTail">What stands behind it.</param>
    /// <param name="pWanted">What the repaired file holds.</param>
    [Test]
    [TestCase('NoClause', 'uA.pas~unit uA;|interface|implementation|~end.~implementation||uses|  System.Math;|', '~')]
    [TestCase('Comment', 'uA.pas~unit uA;|interface|{ the|implementation }|implementation // here|~end.~implementation // here||uses|  System.Math;|', '~')]
    [TestCase('Program', 'pA.dpr~program pA;|~begin|end.~program pA;||uses|  System.Math;|', '~')]
    [TestCase('Clause', 'uA.pas~unit uA;|interface|implementation|uses|  System.SysUtils;|~end.~|uses|  System.Math,|  System.SysUtils;|', '~')]
    [TestCase('UsesInComment', 'uA.pas~unit uA;|interface|implementation|{ it|uses nothing }|~end.~implementation||uses|  System.Math;|', '~')]
    [TestCase('InterfaceClause', 'uA.pas~unit uA;|interface|uses|  System.SysUtils;|implementation|~end.~interface|uses|  System.Math,|  System.SysUtils;|', '~')]
    procedure TheUnitIsNamed(const pName, pHead, pTail, pWanted: string);
    /// <summary>A file with no place for the name is left alone: an include file, a clause that comes from an include file, a clause on the
    /// line of the heading.</summary>
    /// <param name="pName">The file.</param>
    /// <param name="pHead">What stands before the routine.</param>
    /// <param name="pTail">What stands behind it.</param>
    [Test]
    [TestCase('IncludeFile', 'part.inc~~', '~')]
    [TestCase('ClauseFromInclude', 'uA.pas~unit uA;|interface|implementation|{$I MyUses.inc}|~end.', '~')]
    [TestCase('SameLine', 'uA.pas~unit uA;|interface|implementation uses System.SysUtils;|~end.', '~')]
    procedure NoPlace_NothingIsWritten(const pName, pHead, pTail: string);
    /// <summary>Two repairs of one file that need the same new clause, or two units, write one clause.</summary>
    [Test] procedure TwoRepairs_OneClause;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  ROUTINE = 'function Ok(I: Integer): Boolean;|begin|  Result:= (I >= 1) and (I <= 9);|end;|';
  REPAIR = 'InRange(I, 1, 9)';

procedure TDLTV312tailsNewUsesTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312tails');
end;

procedure TDLTV312tailsNewUsesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV312tailsNewUsesTest.Repaired(const pName, pText, pRules: string): string;
begin
  var Path:= TPath.Combine(FWork, pName);
  TFile.WriteAllText(Path, pText.Replace('|', #13#10), TEncoding.ASCII);
  var Args: TArray<string>:= ['lint', Path, '--rule', pRules, '--fix', '--apply', '--library-db', 'none'];
  if ExtractFileExt(pName) <> '.pas' then Args:= Args + ['--no-compile-gate']; { only a unit can be compiled by itself }
  TDLEngine.Run(Args, FWork);
  Result:= TFile.ReadAllText(Path).Replace(#13#10, '|');
end;

procedure TDLTV312tailsNewUsesTest.TheUnitIsNamed(const pName, pHead, pTail, pWanted: string);
begin
  var Text:= Repaired(pName, pHead + ROUTINE + pTail + '|', 'manual-inrange');
  Assert.Contains(Text, REPAIR);
  Assert.Contains(Text, pWanted);
end;

procedure TDLTV312tailsNewUsesTest.NoPlace_NothingIsWritten(const pName, pHead, pTail: string);
begin
  var Before:= pHead + ROUTINE + pTail + '|';
  Assert.AreEqual(Before, Repaired(pName, Before, 'manual-inrange'));
end;

procedure TDLTV312tailsNewUsesTest.TwoRepairs_OneClause;
begin
  var Two:= ROUTINE + ROUTINE.Replace('Ok(', 'Also(');
  var Text:= Repaired('uA.pas', 'unit uA;|interface|implementation|' + Two + 'end.|', 'manual-inrange');
  Assert.Contains(Text, 'implementation||uses|  System.Math;|function Ok');
  Assert.AreEqual(2, Integer(Length(Text.Split([REPAIR]))) - 1, 'control: both places are repaired');
  Text:= Repaired('uB.pas', 'unit uB;|interface|implementation|function Ok(I: Integer; const S: string): Boolean;|begin|  Result:= (I >= 1) and (I <= 9);|' +
    '  if Pos(''a'', S) > 0 then Result:= False;|end;|end.|', 'manual-inrange,pos-for-contains');
  Assert.Contains(Text, REPAIR);
  Assert.Contains(Text, 'S.Contains');
  Assert.AreEqual(1, Integer(Length(Text.Split(['uses']))) - 1, Text);
  Assert.Contains(Text, 'System.Math');
  Assert.Contains(Text, 'System.SysUtils');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312tailsNewUsesTest);

end.
