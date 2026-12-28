unit DLT.V311prec.Rules;

/// <summary>Causes of false findings that 2.11 and 2.12 removed: each harmless shape beside the true fault that looks like it.</summary>
/// <remarks>Each fixture folder tests\lint-project\p31_.. and p312_.. is indexed without a library, then lint-all runs the rules its marks name.
/// `// HIT rule` = the line must carry the rule, `// OK rule` = it must not. // HIT rule @uForm.dfm:5 marks a line of another file. Category v311prec.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per fixture folder: every mark is met.</summary>
  [TestFixture]
  [Category('v311prec')]
  TDLTV311PrecTest = class
  public
    /// <summary>Every HIT and OK mark of the units in a fixture folder is met by lint-all.</summary>
    /// <param name="pFolder">Folder below tests\lint-project.</param>
    /// <param name="pHits">Expected number of HIT marks, so that an unmarked fixture cannot pass by accident.</param>
    [Test]
    [TestCase('locks, floats, properties, left out code, blocks, deletes', 'p31_a,16')]
    [TestCase('two copies of a unit', 'p31_cyc,1')]
    [TestCase('events that every caller tests', 'p31_evt,3')]
    [TestCase('writes through an address, flags, objects from a method', 'p31_def,5')]
    [TestCase('constants count only when nothing else is taken', 'p312_cen,3')]
    [TestCase('with targets, results, counts of points, names, type info', 'p312_a,24')]
    [TestCase('a cast is a target', 'p312_cast,1')]
    [TestCase('a name in a branch this build leaves out', 'p312_branch,1')]
    [TestCase('names in IF directives and include files', 'p312_if,15')]
    procedure MarksAreMet(const pFolder: string; pHits: Integer);
    /// <summary>A generic record of the library is started by its own method: Value.Reset is no read of Value.</summary>
    [Test]
    procedure GenericRecordOfTheLibraryIsStartedByItsMethod;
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

type
  TMark = record
    FileName: string;
    Rule    : string;
    Line    : Integer;
    IsHit   : Boolean;
    function Key: string;
  end;

const
  MARK_RX     = '// (HIT|OK) ([\w-]+)(?: @([\w.]+):(\d+))?';
  MARK_PLACE  = 3;  { group: the file and line of a mark that stands elsewhere }
  SHOWN_CHARS = 300;

function KeyOf(const pFile, pRule: string; pLine: Integer): string;
begin
  Result:= LowerCase(TPath.GetFileName(pFile)) + ':' + pLine.ToString + ' ' + pRule;
end;

function TMark.Key: string;
begin
  Result:= KeyOf(FileName, Rule, Line);
end;

function MarksOf(const pDir: string): TArray<TMark>;
begin
  Result:= nil;
  var Find: TRegEx:= TRegEx.Create(MARK_RX);
  for var F: string in TDirectory.GetFiles(pDir, '*.pas', TSearchOption.soAllDirectories) do
  begin
    var Text: TArray<string>:= TFile.ReadAllLines(F);
    for var I: Integer:= 0 to High(Text) do
      for var M: TMatch in Find.Matches(Text[I]) do
      begin
        var Mark: TMark;
        Mark.FileName:= F;
        Mark.Rule:= M.Groups[2].Value;
        Mark.Line:= I + 1;
        Mark.IsHit:= M.Groups[1].Value = 'HIT';
        if M.Groups.Count > MARK_PLACE then
        begin
          Mark.FileName:= M.Groups[MARK_PLACE].Value;
          Mark.Line:= M.Groups[MARK_PLACE + 1].Value.ToInteger;
        end;
        Result:= Result + [Mark];
      end;
  end;
end;

procedure TDLTV311PrecTest.MarksAreMet(const pFolder: string; pHits: Integer);
begin
  var Work: string:= TDLWorkDir.New('v311prec');
  var Rules: TList<string>:= TList<string>.Create;
  var Found: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + pFolder), Src);
    var Marks: TArray<TMark>:= MarksOf(Src);
    var Hits: Integer:= 0;
    for var M: TMark in Marks do
    begin
      if not Rules.Contains(M.Rule) then Rules.Add(M.Rule);
      if M.IsHit then Inc(Hits);
    end;
    Assert.AreEqual(pHits, Hits, 'HIT marks in the fixture');
    var Cfg: string:= TPath.Combine(Work, 'empty.json');
    TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    TDLEngine.Run(['index', Src, '--db', Db, '--library-db', 'none'], Work);
    TDLProcess.PlainDefaults:= True; { the marks name a rule and its maybe- arm apart }
    var Json: string:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', 'none', '--json', '--quiet', '--config', Cfg,
      '--rules-dir', TDLPaths.Repo('rules'), '--enable', string.Join(',', Rules.ToArray)], Work).StdOut;
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Json);
    try
      Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + Json.Substring(0, SHOWN_CHARS));
      for var F: TJSONValue in TJSONArray(Doc) do
        Found.AddOrSetValue(KeyOf(F.GetValue<string>('file_path', ''), F.GetValue<string>('rule', ''), F.GetValue<Integer>('start_line', 0)), True);
    finally
      Doc.Free;
    end;
    var Wrong: TArray<string>:= nil;
    for var M: TMark in Marks do
      if Found.ContainsKey(M.Key) <> M.IsHit then
        Wrong:= Wrong + [(if M.IsHit then 'missing ' else 'false ') + M.Key];
    Assert.AreEqual('', string.Join('; ', Wrong), 'marks that are not met');
  finally
    TDLProcess.PlainDefaults:= False;
    Found.Free;
    Rules.Free;
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLTV311PrecTest.GenericRecordOfTheLibraryIsStartedByItsMethod;
const
  RULES = 'maybe-used-before-assignment,used-before-assignment';
begin
  var Work: string:= TDLWorkDir.New('v311prec');
  try
    var Lib: string:= TPath.Combine(Work, 'lib');
    var App: string:= TPath.Combine(Work, 'app');
    TDirectory.Copy(TDLPaths.Repo('tests\lint-project\p31_lib\lib'), Lib);
    TDirectory.Copy(TDLPaths.Repo('tests\lint-project\p31_lib\app'), App);
    var LibDb: string:= TPath.Combine(Work, 'lib.sqlite');
    var Db: string:= TPath.Combine(Work, 'app.sqlite');
    TDLEngine.Run(['index', Lib, '--db', LibDb, '--library-db', 'none'], Work);
    TDLEngine.Run(['index', App, '--db', Db, '--library-db', LibDb], Work);
    var Lines: string:= '';
    TDLProcess.PlainDefaults:= True;
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(['lint-all', '--db', Db, '--library-db', LibDb, '--json', '--quiet',
      '--rules-dir', TDLPaths.Repo('rules'), '--rule', RULES], Work).StdOut);
    try
      Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed');
      for var F: TJSONValue in TJSONArray(Doc) do Lines:= Lines + F.GetValue<Integer>('start_line', 0).ToString + ';';
    finally
      Doc.Free;
    end;
    Assert.AreEqual('38;', Lines, 'only the record that is started on one way is reported');
  finally
    TDLProcess.PlainDefaults:= False;
    TDLWorkDir.Drop(Work);
  end;
end;
initialization
  TDUnitX.RegisterTestFixture(TDLTV311PrecTest);

end.
