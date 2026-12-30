unit DLT.V313prec.Rules;

/// <summary>Causes of false and useless findings that 2.13 removed: each harmless shape beside the true finding that looks like it.</summary>
/// <remarks>The marks in tests\lint-project\p313_.. are read as in DLT.V311prec.Rules: `// HIT rule` = the line must carry the rule,
/// `// OK rule` = it must not. The number of HIT marks is the positive control. Category v313prec.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per fixture folder: every mark is met.</summary>
  [TestFixture]
  [Category('v313prec')]
  TDLTV313PrecTest = class
  public
    /// <summary>Every HIT and OK mark of the units in a fixture folder is met by lint-all.</summary>
    /// <param name="pFolder">Folder below tests\lint-project.</param>
    /// <param name="pHits">Expected number of HIT marks, so that an unmarked fixture cannot pass by accident.</param>
    [Test]
    [TestCase('pointer types, families of constants, platform symbols of a library', 'p313_a,6')]
    [TestCase('two units of one name: both export', 'p313_twin,3')]
    [TestCase('a folder and its copy are one finding', 'p313_copies,2')]
    [TestCase('leaks past a Count, scoped enums, constructor comments', 'p313_b,3')]
    [TestCase('hidden exports of a used unit, Write of a stream writer, a named .dcr that is not there', 'p313_c,6')]
    [TestCase('a comment before code this build leaves out hides no use', 'p313_d,1')]
    procedure MarksAreMet(const pFolder: string; pHits: Integer);
    /// <summary>duplicate-unit-on-search-path: the one finding of a copied folder names the other units.</summary>
    [Test] procedure TheFindingOfACopyNamesTheOtherUnits;
    /// <summary>cycle-edge-in-include: six constants of one include are one finding that names the other five by number.</summary>
    [Test] procedure OneIncludeIsOneFinding;
    /// <summary>duplicate-unit-on-search-path: two folders are one pair, whichever path the letter case puts first.</summary>
    [Test] procedure TheOrderOfThePathsMakesNoSecondPair;
    /// <summary>finalization-after-dependency: four units that reach one variable through one routine are one finding; a Boolean is none.</summary>
    [Test] procedure OneCauseIsOneFinalizationFinding;
    /// <summary>duplicate-code: a clone of two units is one finding although the folder has a copy.</summary>
    [Test] procedure ACopiedFolderRepeatsNoClone;
    /// <summary>write-only-local: in a file with bare line feeds a // comment before left-out code ends at its line too.</summary>
    [Test] procedure ACommentEndsAtABareLineFeed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.V311prec.Rules,
  DLT.WorkDir;

{ The findings of one rule over a fixture folder, as JSON. }
function LintFolder(const pFolder, pRule: string): string;
begin
  var Work: string:= TDLWorkDir.New('v313prec');
  try
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    TDLEngine.Run(['index', TDLPaths.Repo('tests\lint-project\' + pFolder), '--db', Db, '--library-db', 'none'], Work);
    Result:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--json', '--quiet', '--rule', pRule], Work).StdOut;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

function CountOf(const pJson, pRule: string): Integer;
begin
  Result:= TRegEx.Matches(pJson, '"rule"\s*:\s*"' + pRule + '"').Count;
end;

procedure TDLTV313PrecTest.MarksAreMet(const pFolder: string; pHits: Integer);
begin
  var Marks: TDLTV311PrecTest:= TDLTV311PrecTest.Create;
  try
    Marks.MarksAreMet(pFolder, pHits);
  finally
    Marks.Free;
  end;
end;

procedure TDLTV313PrecTest.TheFindingOfACopyNamesTheOtherUnits;
const
  RULE = 'duplicate-unit-on-search-path';
begin
  var Json: string:= LintFolder('p313_copies', RULE);
  Assert.AreEqual(2, CountOf(Json, RULE), 'the copied folder and the single pair: ' + Json);
  Assert.Contains(Json, 'The same holds for 3 more units of these folders (uPart2, uPart3, uPart4)');
end;

procedure TDLTV313PrecTest.OneIncludeIsOneFinding;
const
  RULE = 'cycle-edge-in-include';
begin
  var Json: string:= LintFolder('p313_inc', RULE);
  Assert.AreEqual(1, CountOf(Json, RULE), Json);
  Assert.Contains(Json, '`ERR_ONE`');
  Assert.Contains(Json, 'The same holds for 5 more declarations of this include');
end;

procedure TDLTV313PrecTest.TheOrderOfThePathsMakesNoSecondPair;
const
  RULE = 'duplicate-unit-on-search-path';
begin
  var Json: string:= LintFolder('p313_order', RULE);
  Assert.AreEqual(1, CountOf(Json, RULE), Json);
  Assert.Contains(Json, 'The same holds for 2 more units of these folders (Abd, xyz)');
end;

procedure TDLTV313PrecTest.OneCauseIsOneFinalizationFinding;
const
  RULE = 'finalization-after-dependency';
begin
  var Json: string:= LintFolder('p313_final', RULE);
  Assert.AreEqual(1, CountOf(Json, RULE), Json);
  Assert.Contains(Json, 'uBase.GItems');
  Assert.Contains(Json, 'The same holds for 3 more units: uPartB, uPartC, uPartD.');
  Assert.DoesNotContain(Json, 'GEnded');
end;

procedure TDLTV313PrecTest.ACopiedFolderRepeatsNoClone;
const
  RULE = 'duplicate-code';
begin
  var Json: string:= LintFolder('p313_pairs', RULE);
  Assert.AreEqual(1, CountOf(Json, RULE), Json);
end;

procedure TDLTV313PrecTest.ACommentEndsAtABareLineFeed;
const
  RULE = 'write-only-local';
begin
  var Work: string:= TDLWorkDir.New('v313prec');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.CreateDirectory(Src);
    TFile.WriteAllText(TPath.Combine(Src, 'uLeftOut.pas'),
      TFile.ReadAllText(TDLPaths.Repo('tests\lint-project\p313_d\uLeftOut.pas')).Replace(#13#10, #10), TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    TDLEngine.Run(['index', Src, '--db', Db, '--library-db', 'none'], Work);
    var Json: string:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--json', '--quiet', '--rule', RULE], Work).StdOut;
    Assert.AreEqual(1, CountOf(Json, RULE), Json);
    Assert.Contains(Json, 'Kept');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313PrecTest);

end.