unit DLT.V290flowprec29.Arms;

/// <summary>FLOWPREC29 (2.9): used-before-assignment and object-leak report what is proved and are ON; what is only possible is
/// reported by maybe-used-before-assignment and maybe-object-leak, which are OFF.</summary>
/// <remarks>A fixture folder under tests\lint-project is indexed on its own, then lint-all runs with an empty config. A line marked
/// // HIT must carry the proved rule, a line marked // MAYBE the uncertain one, every other line neither. Category
/// v290flowprec29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The two arms of the two rules, on code written for them.</summary>
  [TestFixture]
  [Category('v290flowprec29')]
  TDLTV290FlowPrec29Test = class
  public
    /// <summary>The harness joins the two ids for older tests; here they have to stay apart.</summary>
    [Setup] procedure Setup;
    /// <summary>Puts the harness back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The finding lines of both arms equal the marked lines.</summary>
    /// <param name="pRule">Id of the proved arm.</param>
    /// <param name="pFolder">Folder below tests\lint-project; a sub-folder lib is indexed first, as the library.</param>
    /// <param name="pFile">Fixture file name.</param>
    /// <param name="pHits">Expected number of HIT lines, so that an unmarked fixture cannot pass by accident.</param>
    /// <param name="pMaybes">Expected number of MAYBE lines.</param>
    [Test]
    [TestCase('Write, Str, Val, Inc and their like by position', 'used-before-assignment,flowprec29_uba,uIntrinsics.pas,8,0')]
    [TestCase('no path assigns, or it may have been set elsewhere', 'used-before-assignment,flowprec29_uba,uProved.pas,11,16')]
    [TestCase('nothing takes the object, or something might', 'object-leak,flowprec29_leak,uProvedLeak.pas,9,19')]
    [TestCase('a generic type is not the class of the same name without parameters', 'object-leak,flowprec29_twin,uUsesTwins.pas,2,1')]
    [TestCase('a class of a unit that is not used', 'object-leak,flowprec29_twin,uNoTwins.pas,0,1')]
    procedure ArmsMatchMarks(const pRule, pFolder, pFile: string; pHits, pMaybes: Integer);
    /// <summary>With nothing switched on, the proved arm reports and the uncertain one does not.</summary>
    /// <param name="pRule">Id of the proved arm.</param>
    /// <param name="pFolder">Folder below tests\lint-project.</param>
    /// <param name="pFile">Fixture file name.</param>
    [Test]
    [TestCase('used-before-assignment', 'used-before-assignment,flowprec29_uba,uProved.pas')]
    [TestCase('object-leak', 'object-leak,flowprec29_leak,uProvedLeak.pas')]
    procedure OnlyProvedIsOn(const pRule, pFolder, pFile: string);
    /// <summary>Without an index nobody knows what a method does with its argument, so such a read is no proof; a read in an
    /// expression is.</summary>
    [Test] procedure UnknownCalleeIsNoProof;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.RuleCounts,
  DLT.WorkDir;

const
  HIT_MARK   = '// HIT';
  MAYBE_MARK = '// MAYBE';
  LIB_DIR    = 'lib';

/// <summary>The lines of a lint-all --json answer that report pFile under pRule, sorted, each once, as a comma list.</summary>
function FindingLines(const pJson, pRule, pFile: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed');
    var Lines: TList<Integer>:= TList<Integer>.Create;
    try
      for var F: TJSONValue in TJSONArray(Doc) do
        if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith('\' + pFile, True)
           and not Lines.Contains(F.GetValue<Integer>('start_line', 0)) then
          Lines.Add(F.GetValue<Integer>('start_line', 0));
      Lines.Sort;
      Result:= '';
      for var L: Integer in Lines do Result:= Result + ',' + L.ToString;
    finally
      Lines.Free;
    end;
  finally
    Doc.Free;
  end;
end;

/// <summary>The numbers of the lines of pText that hold pMark, as FindingLines writes them; pCount = how many.</summary>
function MarkedLines(const pText: TArray<string>; const pMark: string; out pCount: Integer): string;
begin
  Result:= '';
  pCount:= 0;
  for var I: Integer:= 0 to High(pText) do
    if pText[I].Contains(pMark) then
    begin
      Inc(pCount);
      Result:= Result + ',' + (I + 1).ToString;
    end;
end;

/// <summary>Indexes a copy of a fixture folder and lints it with an empty config; pMore = further arguments.</summary>
function LintFolder(const pWork, pFolder: string; const pMore: TArray<string>): string;
begin
  var Src: string:= TPath.Combine(pWork, 'src');
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + pFolder), Src);
  var Cfg: string:= TPath.Combine(pWork, 'empty.json');
  TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
  var Db: string:= TPath.Combine(pWork, 'm.sqlite');
  var LibDb: string:= 'none';
  if TDirectory.Exists(TPath.Combine(Src, LIB_DIR)) then
  begin
    LibDb:= TPath.Combine(pWork, 'lib.sqlite');
    var LibSrc: string:= TPath.Combine(pWork, LIB_DIR);
    TDirectory.Move(TPath.Combine(Src, LIB_DIR), LibSrc);
    TDLEngine.Run(['index', LibSrc, '--db', LibDb, '--library-db', 'none'], pWork);
  end;
  TDLEngine.Run(['index', Src, '--db', Db, '--library-db', LibDb], pWork);
  var Args: TArray<string>:= ['lint-all', '--db', Db, '--library-db', LibDb, '--json', '--quiet', '--config', Cfg,
    '--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLEngine.Run(Args + pMore, pWork).StdOut;
end;

procedure TDLTV290FlowPrec29Test.Setup;
begin
  TDLProcess.PlainDefaults:= True;
end;

procedure TDLTV290FlowPrec29Test.TearDown;
begin
  TDLProcess.PlainDefaults:= False;
end;

procedure TDLTV290FlowPrec29Test.ArmsMatchMarks(const pRule, pFolder, pFile: string; pHits, pMaybes: Integer);
begin
  var Work: string:= TDLWorkDir.New('v290flowprec29');
  try
    var Json: string:= LintFolder(Work, pFolder, ['--rule', pRule + ',' + UNSURE_PREFIX + pRule]);
    var Text: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Work, 'src\' + pFile));
    var Hits, Maybes: Integer;
    var Proved: string:= MarkedLines(Text, HIT_MARK, Hits);
    var Unsure: string:= MarkedLines(Text, MAYBE_MARK, Maybes);
    Assert.AreEqual(pHits, Hits, 'HIT marks in the fixture');
    Assert.AreEqual(pMaybes, Maybes, 'MAYBE marks in the fixture');
    Assert.AreEqual(Proved, FindingLines(Json, pRule, pFile), pRule + ': finding lines vs HIT lines');
    Assert.AreEqual(Unsure, FindingLines(Json, UNSURE_PREFIX + pRule, pFile), UNSURE_PREFIX + pRule + ': finding lines vs MAYBE lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV290FlowPrec29Test.OnlyProvedIsOn(const pRule, pFolder, pFile: string);
begin
  var Work: string:= TDLWorkDir.New('v290flowprec29');
  try
    var Json: string:= LintFolder(Work, pFolder, nil);
    Assert.AreNotEqual('', FindingLines(Json, pRule, pFile), pRule + ' is ON');
    Assert.AreEqual('', FindingLines(Json, UNSURE_PREFIX + pRule, pFile), UNSURE_PREFIX + pRule + ' is OFF');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV290FlowPrec29Test.UnknownCalleeIsNoProof;
const
  RULE_ID = 'used-before-assignment';
  FILE_NAME = 'uNoIndex.pas';
  SOURCE = 'unit uNoIndex;'#13#10'interface'#13#10'procedure Take(ASink: TSink);'#13#10'implementation'#13#10'procedure Take(ASink: TSink);'#13#10
    + 'var'#13#10'  Buf: array[0..7] of Byte;'#13#10'  Num: Integer;'#13#10'begin'#13#10'  ASink.Fill(Buf[0], 8);'#13#10
    + '  if Num > 0 then Exit;'#13#10'end;'#13#10'end.'#13#10;
begin
  var Work: string:= TDLWorkDir.New('v290flowprec29');
  try
    var Src: string:= TPath.Combine(Work, FILE_NAME);
    TFile.WriteAllText(Src, SOURCE, TEncoding.ASCII);
    var Json: string:= TDLEngine.Run(['lint', Src, '--json', '--rule', RULE_ID + ',' + UNSURE_PREFIX + RULE_ID], Work).StdOut;
    Assert.AreEqual(',11', FindingLines(Json, RULE_ID, FILE_NAME), 'the comparison is a proved read');
    Assert.AreEqual(',10', FindingLines(Json, UNSURE_PREFIX + RULE_ID, FILE_NAME), 'the argument of an unknown method is not');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290FlowPrec29Test);

end.