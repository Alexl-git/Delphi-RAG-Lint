unit DLT.V311open.Report;

/// <summary>One cause gives one finding, and the finding says how often it was met (2.11).</summary>
/// <remarks>A fixture folder below tests\lint-project is indexed with the small library o31_lib. A line marked `// HIT rule` must carry
/// the rule, `// OK rule` must not; `// HIT rule :text` also asks for this text in the message. Category v311open.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The marks of the fixtures and the fold of the printed report.</summary>
  [TestFixture]
  [Category('v311open')]
  TDLTV311OpenTest = class
  public
    /// <summary>Every HIT and OK mark of a fixture folder is met by lint-all.</summary>
    /// <param name="pFolder">Folder below tests\lint-project.</param>
    /// <param name="pHits">Expected number of HIT marks, so that an unmarked fixture cannot pass by accident.</param>
    [Test]
    [TestCase('reads of one variable', 'o31_reads,9')]
    [TestCase('units, forms, packages, tables', 'o31_whole,26')]
    procedure MarksAreMet(const pFolder: string; pHits: Integer);
    /// <summary>Five equal findings of one file are one printed line; four are four; JSON and the count keep all.</summary>
    [Test]
    procedure PrintedReportSaysTheSameWordsOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  MARK_RX     = '// (HIT|OK) ([\w-]+)(?: @([\w.]+:\d+))?(?: :(.+))?$';
  MARK_PLACE  = 3;  { group: the file and line of a mark that stands elsewhere }
  MARK_TEXT   = 4;  { group: the words the message must hold }
  SHOWN_CHARS = 300;

{ Indexes the small library and APP below pWork; the answer is the project index, pLib gets the library index. }
function IndexApp(const pWork, pApp: string; out pLib: string): string;
begin
  pLib:= TPath.Combine(pWork, 'lib.sqlite');
  Result:= TPath.Combine(pWork, 'app.sqlite');
  TDLEngine.Run(['index', TDLPaths.Repo('tests\lint-project\o31_lib'), '--db', pLib, '--library-db', 'none'], pWork);
  TDLEngine.Run(['index', pApp, '--db', Result, '--library-db', pLib], pWork);
end;

procedure TDLTV311OpenTest.MarksAreMet(const pFolder: string; pHits: Integer);
begin
  var Work: string:= TDLWorkDir.New('v311open');
  var Rules: TList<string>:= TList<string>.Create;
  var Found: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + pFolder), Src);
    { marks of unused-global stand in the interface part too, which the rule judges only with this setting (2.18) }
    TFile.WriteAllText(TPath.Combine(Work, 'drag-lint-lint.json'), '{"params":{"unused-global":{"sections":"all"}}}', TEncoding.ASCII);
    var Find: TRegEx:= TRegEx.Create(MARK_RX);
    for var F: string in TDirectory.GetFiles(Src, '*.*', TSearchOption.soAllDirectories) do
      for var Line: string in TFile.ReadAllLines(F) do
      begin
        var M: TMatch:= Find.Match(Line);
        if M.Success and not Rules.Contains(M.Groups[2].Value) then Rules.Add(M.Groups[2].Value);
      end;
    var Lib: string;
    var Db: string:= IndexApp(Work, Src, Lib);
    TDLProcess.PlainDefaults:= True; { the marks name a rule and its maybe- arm apart }
    var Json: string:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', Lib, '--json', '--quiet',
      '--rules-dir', TDLPaths.Repo('rules'), '--rule', string.Join(',', Rules.ToArray)], Work).StdOut;
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Json);
    try
      Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + Json.Substring(0, SHOWN_CHARS));
      for var F: TJSONValue in TJSONArray(Doc) do
      begin
        var Place: string:= LowerCase(F.GetValue<string>('file_path', '')) + ':' + F.GetValue<Integer>('start_line', 0).ToString + ' '
          + F.GetValue<string>('rule', '');
        Found.AddOrSetValue(Place, F.GetValue<string>('message', ''));
        { for a mark with @file:line; TPath.GetFileName would cut at the colon before the line }
        Found.AddOrSetValue(Place.Substring(Place.LastIndexOf('\') + 1), F.GetValue<string>('message', ''));
      end;
    finally
      Doc.Free;
    end;
    var Hits: Integer:= 0;
    var Wrong: TArray<string>:= nil;
    for var F: string in TDirectory.GetFiles(Src, '*.*', TSearchOption.soAllDirectories) do
    begin
      var Text: TArray<string>:= TFile.ReadAllLines(F);
      for var I: Integer:= 0 to High(Text) do
      begin
        var M: TMatch:= Find.Match(Text[I]);
        if not M.Success then Continue;
        var IsHit: Boolean:= M.Groups[1].Value = 'HIT';
        if IsHit then Inc(Hits);
        var Said: string:= '';
        var Spot: string:= LowerCase(F) + ':' + (I + 1).ToString;
        if (M.Groups.Count > MARK_PLACE) and (M.Groups[MARK_PLACE].Value <> '') then Spot:= LowerCase(M.Groups[MARK_PLACE].Value);
        var There: Boolean:= Found.TryGetValue(Spot + ' ' + M.Groups[2].Value, Said);
        var Place: string:= Spot.Substring(Spot.LastIndexOf('\') + 1) + ' ' + M.Groups[2].Value;
        if There <> IsHit then Wrong:= Wrong + [(if IsHit then 'missing ' else 'false ') + Place]
        else if (M.Groups.Count > MARK_TEXT) and not Said.Contains(M.Groups[MARK_TEXT].Value) then Wrong:= Wrong + ['other words ' + Place + ': ' + Said];
      end;
    end;
    Assert.AreEqual('', string.Join('; ', Wrong), 'marks that are not met');
    Assert.AreEqual(pHits, Hits, 'HIT marks in the fixture');
  finally
    TDLProcess.PlainDefaults:= False;
    Found.Free;
    Rules.Free;
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV311OpenTest.PrintedReportSaysTheSameWordsOnce;

  function UnitWithRaises(const pName: string; pCount: Integer): string;
  begin
    Result:= 'unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'procedure Run(A: Integer);'#13#10#13#10'implementation'#13#10#13#10
      + 'uses'#13#10'  System.SysUtils;'#13#10#13#10'procedure Run(A: Integer);'#13#10'begin'#13#10;
    for var I: Integer:= 1 to pCount do Result:= Result + Format('  if A = %d then raise Exception.Create(''no'');'#13#10, [I]);
    Result:= Result + 'end;'#13#10#13#10'end.'#13#10;
  end;

const
  FIVE = 5;
  FOUR = 4;
begin
  var Work: string:= TDLWorkDir.New('v311open');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.CreateDirectory(Src);
    TFile.WriteAllText(TPath.Combine(Src, 'uFive.pas'), UnitWithRaises('uFive', FIVE), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Src, 'uFour.pas'), UnitWithRaises('uFour', FOUR), TEncoding.ASCII);
    var Lib: string;
    var Db: string:= IndexApp(Work, Src, Lib);
    var Printed: string:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', Lib, '--rules-dir', TDLPaths.Repo('rules'),
      '--output', TPath.Combine(Work, 'report.txt'), '--rule', 'raise-bare-exception'], Work).StdOut;
    Assert.AreEqual(1, TRegEx.Matches(Printed, 'uFive\.pas:\d+:\d+ +\[').Count, 'one line for five equal findings: ' + Printed);
    Assert.AreEqual(FOUR, TRegEx.Matches(Printed, 'uFour\.pas:\d+:\d+ +\[').Count, 'four are printed one by one');
    Assert.Contains(Printed, '(the same at lines 15, 16, 17 and 1 more)');
    Assert.Contains(Printed, 'lint-all: 9 finding(s)');
    Assert.Contains(Printed, 'note: 4 of the findings stand in the line of another one');
    Assert.Contains(TFile.ReadAllText(TPath.Combine(Work, 'report.txt')), '(the same at lines 15, 16, 17 and 1 more)');
    var Json: string:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', Lib, '--rules-dir', TDLPaths.Repo('rules'), '--json', '--quiet',
      '--rule', 'raise-bare-exception'], Work).StdOut;
    Assert.AreEqual(FIVE + FOUR, TRegEx.Matches(Json, '"rule": *"raise-bare-exception"').Count, 'JSON keeps every finding');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311OpenTest);

end.