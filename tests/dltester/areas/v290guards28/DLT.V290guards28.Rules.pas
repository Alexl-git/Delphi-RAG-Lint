unit DLT.V290guards28.Rules;

/// <summary>True faults that an exemption of 2.8 had silenced, each beside the harmless shape the exemption was made for.</summary>
/// <remarks>Each fixture folder tests\lint-project\g28_.. is indexed without a library, then lint-all runs the rules its marks name.
/// `// HIT rule` = the line must carry the rule, `// OK rule` = it must not. // HIT rule @uForm.dfm:5 marks a line of another file. Category v290guards28.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per fixture folder: every mark is met.</summary>
  [TestFixture]
  [Category('v290guards28')]
  TDLTV290Guards28Test = class
  public
    /// <summary>Every HIT and OK mark of the units in a fixture folder is met by lint-all.</summary>
    /// <param name="pFolder">Folder below tests\lint-project.</param>
    /// <param name="pHits">Expected number of HIT marks, so that an unmarked fixture cannot pass by accident.</param>
    [Test]
    [TestCase('credentials, addresses, plain FTP', 'g28_sec,20')]
    [TestCase('rules that are queries', 'g28_qry,15')]
    [TestCase('threads', 'g28_v_thr,5')]
    [TestCase('registry, ciphers, command line', 'g28_v_reg,7')]
    [TestCase('events', 'g28_v_evt,4')]
    [TestCase('console', 'g28_v_con,4')]
    [TestCase('memory, handles', 'g28_v_mem,3')]
    [TestCase('dictionary keys, money', 'g28_v_sql,3')]
    [TestCase('one GUID for two interfaces', 'g28_v_guid,1')]
    [TestCase('controls only switched off', 'g28_v_unc,1')]
    [TestCase('required fields', 'g28_v_dfm,4')]
    [TestCase('command lines, addresses, casts, locks', 'g28_a_sec,12')]
    [TestCase('swallowed, constructors, floats, cursors, abstract classes', 'g28_a_a,14')]
    [TestCase('owners, pairs, fields', 'g28_a_b,7')]
    [TestCase('freed parameters, properties', 'g28_a_c,7')]
    [TestCase('a with over a new object', 'g28_a_d,1')]
    [TestCase('double free, interfaces that are nil', 'g28_f_a,10')]
    [TestCase('leaks of a conditional creation, a Release that frees nothing', 'g28_f_b,3')]
    [TestCase('reads before a value: loops, with, addresses', 'g28_f_c,5')]
    [TestCase('double stores, results and out parameters', 'g28_f_d,3')]
    [TestCase('leak behind an except arm', 'g28_f_e,1')]
    [TestCase('unused parameters of plain methods', 'g28_f_f,2')]
    [TestCase('getters two calls deep, private members', 'g28_f_h,3')]
    [TestCase('fields and globals nobody sets, text files', 'g28_f_i,8')]
    [TestCase('classes, loops, threads, floats', 'w52_a,8')]
    [TestCase('leaks, reads, dead stores, parameters, private members', 'w52_f,13')]
    [TestCase('constructors, evaluation order, interfaces of components', 'w52_v,3')]
    [TestCase('a password constant named like its value', 'w52_cred,1')]
    [TestCase('zeros over a new record, a library that keeps its cursors', 'w52_mem,6')]
    [TestCase('a guard that a call only reads', 'w52_call,1')]
    [TestCase('datasets that another object owns', 'w52_data,13')]
    [TestCase('interfaces behind a failure flag', 'w52_nai,13')]
    [TestCase('threads that only ask the application', 'w52_ui,2')]
    [TestCase('number fields and directory searches', 'w52_sql,6')]
    [TestCase('uses clauses of other builds', 'w52_uses,6')]
    [TestCase('threads that keep every exception in', 'r3_thr,17')]
    [TestCase('records emptied by hand, blocks that grow', 'r3_mem,15')]
    [TestCase('forms and sheets that open, cursors of others', 'r3_data,5')]
    [TestCase('table names of the catalogue, whole statements', 'r3_sql,6')]
    [TestCase('findings behind a place where an expression finds nothing', 'r3_grp,2')]
    procedure MarksAreMet(const pFolder: string; pHits: Integer);
    /// <summary>A memory check that fails in one routine loses the findings of that routine only, and the run names the line.</summary>
    [Test]
    procedure OneFailedRoutineCostsOnlyItself;
  end;

implementation

uses
  Winapi.Windows,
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

procedure TDLTV290Guards28Test.MarksAreMet(const pFolder: string; pHits: Integer);
begin
  var Work: string:= TDLWorkDir.New('v290guards28');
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

procedure TDLTV290Guards28Test.OneFailedRoutineCostsOnlyItself;
const
  FAULT_ENV = 'DRAGLINT_TEST_FAULT';
  LEAK_RULE = 'raw-memory-leak';

  { the lines of the rule, and the message of the row that names a failed check }
  function LinesOf(const pJson: string; out pNote: string): string;
  begin
    Result:= '';
    pNote := '';
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
    try
      Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
      for var F: TJSONValue in TJSONArray(Doc) do
        if F.GetValue<string>('rule', '') = LEAK_RULE then Result:= Result + F.GetValue<Integer>('start_line', 0).ToString + ';'
        else if F.GetValue<string>('rule', '') = 'rule-skipped-error' then pNote:= pNote + F.GetValue<string>('message', '');
    finally
      Doc.Free;
    end;
  end;

begin
  var Work: string:= TDLWorkDir.New('v290guards28');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.CreateDirectory(Src);
    TFile.Copy(TDLPaths.Repo('tests\lint-project\r3_mem\uWrap.pas'), TPath.Combine(Src, 'uWrap.pas'));
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    TDLEngine.Run(['index', Src, '--db', Db, '--library-db', 'none'], Work);
    var Args: TArray<string>:= ['lint-all', '--db', Db, '--library-db', 'none', '--json', '--quiet', '--rules-dir', TDLPaths.Repo('rules'), '--rule', LEAK_RULE];
    var Note: string;
    Assert.AreEqual('58;66;74;', LinesOf(TDLEngine.Run(Args, Work).StdOut, Note), 'the sound run');
    Assert.AreEqual('', Note, 'nothing fails in the sound run');
    SetEnvironmentVariable(FAULT_ENV, LEAK_RULE + '@lose');
    try
      Assert.AreEqual('58;74;', LinesOf(TDLEngine.Run(Args, Work).StdOut, Note), 'only the routine with the fault is missing');
    finally
      SetEnvironmentVariable(FAULT_ENV, nil);
    end;
    Assert.IsTrue(Note.Contains('uWrap.pas') and Note.Contains('only the code that starts in line 62'), 'the row names the line: ' + Note);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290Guards28Test);

end.
