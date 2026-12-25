unit DLT.V270claims27b.Claims;

/// <summary>Table-driven proof that our rules find what we claim (2.7 CLAIMS27-B).</summary>
/// <remarks>The table tests\lint-claims\b\claims-b.tsv maps a case to rules; the marks in the fixture units say on which line a finding must (T, V) or must not (N) appear, see the README.md there. A rule that goes silent turns a test red with case, unit and line. Category v270claims27b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The marked lines of the claim fixtures against the findings of three kinds of run.</summary>
  [TestFixture]
  [Category('v270claims27b')]
  TDLTV270Claims27BTest = class
  public
    /// <summary>Every case of the table has its textbook, variant and counter lines, and every mark is a case of the table.</summary>
    [Test]
    procedure TableAndMarksAgree;
    /// <summary>lint of each file without an index reports every T / V line that needs none, and no N line.</summary>
    [Test]
    procedure PlainLintFindsTheClaims;
    /// <summary>lint-all over the project index reports every T / V line except those that need the library, and no N line.</summary>
    [Test]
    procedure IndexedLintFindsTheClaims;
    /// <summary>lint-all with a library index reports the T / V lines marked #, and no N line.</summary>
    [Test]
    procedure LibraryLintFindsTheClaims;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA        = 'v270claims27b';
  FIXTURES    = 'tests\lint-claims\b';
  TABLE_FILE  = 'claims-b.tsv';
  CONFIG_FILE = 'claims.config.json';
  PROJECT     = 'ClaimsB.dpr';
  NO_COMPILE  = '\nocompile\';
  MARK_START  = '//~';
  MARK_REGEX  = '([TVNG])([*#]?):([a-z0-9-]+)';
  SHOWN_CHARS = 200;
  { cases whose rule has no counter line of its own: the other units are the counter case }
  NO_COUNTER: array of string = ['cognitive', 'double-const', 'line-width', 'parse-failure', 'unit-name'];
  { one unit or one project is the whole case, a variant would repeat it }
  NO_VARIANT: array of string = ['forbidden-import', 'form-fmx', 'hints-off', 'line-width', 'many-nested', 'nesting-depth', 'unit-name'];

type
  { One mark of a fixture line. }
  TClaimMark = record
    Path : string;   { below the fixture folder }
    Line : Integer;
    Kind : Char;
    Needs: string;   { '', '*' index, '#' library }
    Name : string;   { the case }
  end;

  { The fixtures copied without their marks, the marks, the table, and the findings of one run. }
  TClaimRun = class
  private
    FWork : string;
    FMarks: TList<TClaimMark>;
    FTable: TDictionary<string, TArray<string>>;
    FHits : TDictionary<string, Boolean>;
    procedure CopyUnit(const pFile: string);
    procedure LoadTable;
    procedure Collect(const pJson: string);
    function Fired(const pMark: TClaimMark): Boolean;
    function RuleList: string;
    function LintArgs(const pVerb: TArray<string>; const pLibrary: string): TArray<string>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure LintFiles;
    procedure LintProject(const pLibrary: string);
    function IndexLibrary: string;
    procedure Check(const pNeeds: TArray<string>; pBroken: Boolean);
    property Marks: TList<TClaimMark> read FMarks;
    property Table: TDictionary<string, TArray<string>> read FTable;
  end;

function IsOneOf(const pName: string; const pList: array of string): Boolean;
begin
  for var S: string in pList do
    if S = pName then Exit(True);
  Result:= False;
end;

constructor TClaimRun.Create;
begin
  inherited Create;
  FMarks:= TList<TClaimMark>.Create;
  FTable:= TDictionary<string, TArray<string>>.Create;
  FHits := TDictionary<string, Boolean>.Create;
  FWork := TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURES), TPath.Combine(FWork, 'src'));
  TFile.Copy(TDLPaths.Repo(FIXTURES + '\claims-layers.json'), TPath.Combine(FWork, 'drag-lint-layers.json'));
  LoadTable;
  for var F: string in TDirectory.GetFiles(TPath.Combine(FWork, 'src'), '*.*', TSearchOption.soAllDirectories) do
    if IsOneOf(LowerCase(TPath.GetExtension(F)), ['.pas', '.dpr']) then CopyUnit(F);
end;

destructor TClaimRun.Destroy;
begin
  if FWork <> '' then TDLWorkDir.Drop(FWork);
  FHits.Free;
  FTable.Free;
  FMarks.Free;
  inherited Destroy;
end;

{ Notes the marks of pFile and writes it back without them. }
procedure TClaimRun.CopyUnit(const pFile: string);
begin
  var Text: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Text) do
  begin
    var At: Integer:= Text[I].IndexOf(MARK_START);
    if At < 0 then Continue;
    for var M: TMatch in TRegEx.Matches(Text[I].Substring(At + Length(MARK_START)), MARK_REGEX) do
    begin
      var Mark: TClaimMark;
      Mark.Path := pFile;
      Mark.Line := I + 1;
      Mark.Kind := M.Groups[1].Value[1];
      Mark.Needs:= M.Groups[2].Value;
      Mark.Name := M.Groups[3].Value;
      FMarks.Add(Mark);
    end;
    { exactly one blank belongs to the mark: a case about trailing blanks keeps its own }
    if (At > 0) and (Text[I].Chars[At - 1] = ' ') then Dec(At);
    Text[I]:= Text[I].Substring(0, At);
  end;
  TFile.WriteAllText(pFile, string.Join(#13#10, Text) + #13#10, TEncoding.ASCII);
end;

procedure TClaimRun.LoadTable;
begin
  var Rows: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURES + '\' + TABLE_FILE));
  for var I: Integer:= 1 to High(Rows) do
  begin
    var Cells: TArray<string>:= Rows[I].Split([#9]);
    if Length(Cells) = 2 then FTable.Add(Cells[0], Cells[1].Split([',']));
  end;
end;

function TClaimRun.RuleList: string;
begin
  Result:= '';
  for var Rules: TArray<string> in FTable.Values do
    Result:= Result + ',' + string.Join(',', Rules);
  Result:= Result.Substring(1);
end;

function TClaimRun.LintArgs(const pVerb: TArray<string>; const pLibrary: string): TArray<string>;
begin
  Result:= pVerb + ['--json', '--quiet', '--enable', RuleList, '--config', TDLPaths.Repo(FIXTURES + '\' + CONFIG_FILE),
    '--library-db', pLibrary, '--rules-dir', TDLPaths.Repo('rules')];
end;

procedure TClaimRun.Collect(const pJson: string);
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
      FHits.AddOrSetValue(LowerCase(TPath.GetFileName(F.GetValue<string>('file_path', ''))) + '|' +
        IntToStr(F.GetValue<Integer>('start_line', 0)) + '|' + F.GetValue<string>('rule', ''), True);
  finally
    Doc.Free;
  end;
end;

procedure TClaimRun.LintFiles;
begin
  var Done: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var M: TClaimMark in FMarks do
      if Done.TryAdd(M.Path, True) then
        Collect(TDLEngine.Run(LintArgs(['lint', M.Path], 'none'), FWork).StdOut);
  finally
    Done.Free;
  end;
end;

{ The stand-in for the platform library, indexed; the path of its database. }
function TClaimRun.IndexLibrary: string;
begin
  Result:= TPath.Combine(FWork, 'library.sqlite');
  TDLEngine.Run(['index', TDLPaths.Repo(FIXTURES + '\library'), '--db', Result, '--library-db', 'none'], FWork);
end;

procedure TClaimRun.LintProject(const pLibrary: string);
begin
  var Db: string:= TPath.Combine(FWork, 'claims.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'src\' + PROJECT), '--db', Db, '--library-db', pLibrary], FWork);
  Collect(TDLEngine.Run(LintArgs(['lint-all', '--db', Db], pLibrary), FWork).StdOut);
end;

function TClaimRun.Fired(const pMark: TClaimMark): Boolean;
begin
  for var Rule: string in FTable[pMark.Name] do
    if FHits.ContainsKey(LowerCase(TPath.GetFileName(pMark.Path)) + '|' + IntToStr(pMark.Line) + '|' + Rule) then Exit(True);
  Result:= False;
end;

{ Every T / V mark whose need is in pNeeds fired and no N mark did; pBroken adds the units that are in no project. }
procedure TClaimRun.Check(const pNeeds: TArray<string>; pBroken: Boolean);
begin
  var Wrong: string:= '';
  var Wanted: Integer:= 0;
  for var M: TClaimMark in FMarks do
  begin
    if M.Path.ToLower.Contains(NO_COMPILE) and not pBroken then Continue;
    var Want: Boolean:= CharInSet(M.Kind, ['T', 'V']) and IsOneOf(M.Needs, pNeeds);
    if Want then Inc(Wanted);
    if not (Want or (M.Kind = 'N')) then Continue;
    if Fired(M) <> Want then
      Wrong:= Wrong + Format('%s%s (%s) %s:%d %s', [sLineBreak, M.Name, string.Join(',', FTable[M.Name]), TPath.GetFileName(M.Path), M.Line,
        if Want then 'is SILENT' else 'FIRES on correct code']);
  end;
  Assert.IsTrue(Wanted > 0, 'marks to check');
  Assert.AreEqual('', Wrong, 'claims that do not hold');
end;

procedure TDLTV270Claims27BTest.TableAndMarksAgree;
begin
  var Run: TClaimRun:= TClaimRun.Create;
  try
    var Kinds: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      var Wrong: string:= '';
      for var M: TClaimMark in Run.Marks do
      begin
        if not Run.Table.ContainsKey(M.Name) then Wrong:= Wrong + sLineBreak + M.Name + ': not in ' + TABLE_FILE;
        var Seen: string:= '';
        Kinds.TryGetValue(M.Name, Seen);
        Kinds.AddOrSetValue(M.Name, Seen + M.Kind);
      end;
      for var Name: string in Run.Table.Keys do
      begin
        var Seen: string:= '';
        Kinds.TryGetValue(Name, Seen);
        if not (Seen.Contains('T') or Seen.Contains('G')) then Wrong:= Wrong + sLineBreak + Name + ': no textbook line';
        if not (Seen.Contains('N') or IsOneOf(Name, NO_COUNTER)) then Wrong:= Wrong + sLineBreak + Name + ': no counter line';
        if (Length(Seen.Replace('N', '')) < 2) and not IsOneOf(Name, NO_VARIANT) then Wrong:= Wrong + sLineBreak + Name + ': no variant';
      end;
      Assert.AreEqual('', Wrong, 'table and marks');
    finally
      Kinds.Free;
    end;
  finally
    Run.Free;
  end;
end;

procedure TDLTV270Claims27BTest.PlainLintFindsTheClaims;
begin
  var Run: TClaimRun:= TClaimRun.Create;
  try
    Run.LintFiles;
    Run.Check([''], True);
  finally
    Run.Free;
  end;
end;

procedure TDLTV270Claims27BTest.IndexedLintFindsTheClaims;
begin
  var Run: TClaimRun:= TClaimRun.Create;
  try
    Run.LintProject('none');
    Run.Check(['', '*'], False);
  finally
    Run.Free;
  end;
end;

procedure TDLTV270Claims27BTest.LibraryLintFindsTheClaims;
begin
  var Run: TClaimRun:= TClaimRun.Create;
  try
    Run.LintProject(Run.IndexLibrary);
    Run.Check(['#'], False);
  finally
    Run.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270Claims27BTest);

end.