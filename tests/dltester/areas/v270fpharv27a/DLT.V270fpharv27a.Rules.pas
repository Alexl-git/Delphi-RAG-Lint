unit DLT.V270fpharv27a.Rules;

/// <summary>False positives of the lint rules a to f that 2.7 removes, each with the finding that must stay.</summary>
/// <remarks>Each fixture folder under tests\lint-project is indexed on its own, then lint-all runs the one rule with an empty
/// config. A line marked // HIT must carry the rule, every other line must not. Category v270fpharv27a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per fixture unit: the finding lines are exactly the HIT lines.</summary>
  [TestFixture]
  [Category('v270fpharv27a')]
  TDLTV270FpHarv27ATest = class
  public
    /// <summary>The finding lines of a rule in a fixture unit equal its HIT lines.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFolder">Folder below tests\lint-project; a sub-folder lib is indexed first, as the library.</param>
    /// <param name="pFile">Fixture file name.</param>
    /// <param name="pHits">Expected number of HIT lines, so that an unmarked fixture cannot pass by accident.</param>
    [Test]
    [TestCase('concat: a loop the source bounds is silent', 'concat-in-loop,fph27a_concat,uConcatFixed.pas,5')]
    [TestCase('concat: failed rows of a test are silent', 'concat-in-loop,fph27a_concat,uConcatInTest.pas,1')]
    [TestCase('concat: the same code in production', 'concat-in-loop,fph27a_concat,uConcatInCode.pas,2')]
    [TestCase('dpr: console test program is silent', 'dpr-declares-routine,fph27a_dpr,ParserTests.dpr,0')]
    [TestCase('dpr: console tool is silent', 'dpr-declares-routine,fph27a_dpr,Exporter.dpr,0')]
    [TestCase('dpr: test name without console', 'dpr-declares-routine,fph27a_dpr,LatestTests.dpr,1')]
    [TestCase('dpr: console program of any name is silent', 'dpr-declares-routine,fph27a_dpr,Contest.dpr,0')]
    [TestCase('envy: fixture class and set-up are silent', 'feature-envy,fph27a_envy,uRigTests.pas,1')]
    [TestCase('envy: the creator is silent', 'feature-envy,fph27a_envy,uDriver.pas,2')]
    [TestCase('drift: a callback argument raises', 'doc-drift,fph27a_drift,uCallback.pas,3')]
    [TestCase('narrow: count and index of a container', 'assignment-narrows,fph27a_narrow,uNarrow.pas,3')]
    procedure HitLinesOnly(const pRule, pFolder, pFile: string; pHits: Integer);
    /// <summary>duplicate-code is dropped on the header of a generated routine around a DB-RAD region, and only there.</summary>
    [Test]
    procedure GeneratedRoutineShell;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DRagLint.Lint.GeneratedCode,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  HIT_MARK    = '// HIT';
  LIB_DIR     = 'lib';
  SHOWN_CHARS = 300;

/// <summary>The lines of a lint-all --json answer (a bare array) that report pFile, as a sorted comma list.</summary>
function FindingLines(const pJson, pRule, pFile: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    var Lines: TList<Integer>:= TList<Integer>.Create;
    try
      for var F: TJSONValue in TJSONArray(Doc) do
        if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith('\' + pFile, True) then
          Lines.Add(F.GetValue<Integer>('start_line', 0));
      Lines.Sort;
      var Parts: TArray<string>:= nil;
      for var L: Integer in Lines do
        Parts:= Parts + [L.ToString];
      Result:= string.Join(',', Parts);
    finally
      Lines.Free;
    end;
  finally
    Doc.Free;
  end;
end;

// positive-control: assignment-narrows, concat-in-loop, doc-drift, dpr-declares-routine, feature-envy
procedure TDLTV270FpHarv27ATest.HitLinesOnly(const pRule, pFolder, pFile: string; pHits: Integer);
begin
  var Work: string:= TDLWorkDir.New('v270fpharv27a');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + pFolder), Src);
    var Cfg: string:= TPath.Combine(Work, 'empty.json');
    TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    var LibDb: string:= 'none';
    if TDirectory.Exists(TPath.Combine(Src, LIB_DIR)) then
    begin
      LibDb:= TPath.Combine(Work, 'lib.sqlite');
      var LibSrc: string:= TPath.Combine(Work, LIB_DIR);
      TDirectory.Move(TPath.Combine(Src, LIB_DIR), LibSrc);
      TDLEngine.Run(['index', LibSrc, '--db', LibDb, '--library-db', 'none'], Work);
    end;
    TDLEngine.Run(['index', Src, '--db', Db, '--library-db', LibDb], Work);
    var Json: string:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', LibDb, '--json', '--quiet', '--config', Cfg,
      '--rules-dir', TDLPaths.Repo('rules'), '--rule', pRule], Work).StdOut;
    var Want: TArray<string>:= nil;
    var Text: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, pFile));
    for var I: Integer:= 0 to High(Text) do
      if Text[I].Contains(HIT_MARK) then
        Want:= Want + [(I + 1).ToString];
    Assert.AreEqual(pHits, Integer(Length(Want)), 'HIT marks in the fixture');
    Assert.AreEqual(string.Join(',', Want), FindingLines(Json, pRule, pFile), pRule + ': finding lines vs HIT lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

// positive-control: duplicate-code
procedure TDLTV270FpHarv27ATest.GeneratedRoutineShell;
const
  DUPLICATE = 'duplicate-code';
  SHELL_LINE = 3;
  HAND_LINE = 9;
  UNIT_LINES: array[0..14] of string = ('unit uGen;', 'implementation', 'function TData.Load: Boolean;', 'begin', '  {$REGION ''DB-RAD CL-LOAD hash=0123456789abcdef''}',
    '  Result:= True;', '  {$ENDREGION}', 'end;', 'function TData.Hand: Boolean;', 'begin', '  Result:= False;', 'end;',
    '{$REGION ''DB-RAD TAIL hash=0123456789abcdef''}', '{$ENDREGION}', 'end.');
begin
  var Work: string:= TDLWorkDir.New('v270fpharv27a');
  try
    var Src: string:= TPath.Combine(Work, 'uGen.pas');
    TFile.WriteAllText(Src, string.Join(#13#10, UNIT_LINES), TEncoding.ASCII);
    Assert.IsTrue(DropForGeneratedCode(DUPLICATE, Src, SHELL_LINE), 'the routine around a region is the generator''s');
    Assert.IsFalse(DropForGeneratedCode(DUPLICATE, Src, HAND_LINE), 'a hand method is reported, a region after its end is not its own');
    Assert.IsFalse(DropForGeneratedCode('method-too-long', Src, SHELL_LINE), 'only duplicate-code');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270FpHarv27ATest);

end.
