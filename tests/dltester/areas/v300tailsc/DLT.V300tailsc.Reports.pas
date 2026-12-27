unit DLT.V300tailsc.Reports;

/// <summary>2.10 TAILS300C: a flag about writing that a command does not obey is refused; `lint --fix` reports what is in the files
/// at the end; concat-in-loop is silent about arrays; --rules-dir moves the data files too.</summary>
/// <remarks>Category v300tailsc. The Write_ tests build a small project and hold a compiler slot.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Each test writes its files into a folder of its own.</summary>
  [TestFixture]
  [Category('v300tailsc')]
  TDLV300TailsCTest = class
  strict private
    FWork: string;
    function PathOf(const pName: string): string;
    procedure Put(const pName, pText: string);
    function TextOf(const pName: string): string;
    procedure Index;
    procedure PutProject(const pMain: string);
    function FixAll(const pRule: string; const pMore: array of string): string;
    function LinesOf(const pMore: array of string): string;
    procedure PutForm;
    function SaidWith(const pRule: string; const pMore: array of string): string;
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`unwith --apply --no-compile-gate` on an indexed project: exit 2, the reason, the unit as before.</summary>
    [Test] procedure Unwith_NoCompileGate;
    /// <summary>`lint --fix --apply --dry-run` wrote the file; it is refused, and without --apply it still shows the plan.</summary>
    [Test] procedure Lint_DryRunWithApply;
    /// <summary>A flag the command would ignore: exit 2 and a line that names both.</summary>
    /// <param name="pCommand">The command line, words split by blanks.</param>
    /// <param name="pFlag">The flag named in the refusal.</param>
    [Test]
    [TestCase('safe-delete plan', 'safe-delete --name A.B --apply --plan|--plan', '|')]
    [TestCase('find-unit dry run', 'find-unit --name A --in x.pas --apply --dry-run|--dry-run', '|')]
    [TestCase('extract-method no-compile', 'extract-method --in x.pas --from-line 1 --to-line 2 --name N --apply --no-compile|--no-compile', '|')]
    [TestCase('narrow-param no gate', 'narrow-param --routine A.B --apply --no-compile-gate|--no-compile-gate', '|')]
    [TestCase('rename no gate', 'rename --qname A.B --to C --no-compile-gate|--no-compile-gate', '|')]
    [TestCase('document gate', 'document --unit x.pas --apply --compile-gate|--compile-gate', '|')]
    [TestCase('uses-fix backup', 'uses-fix x.pas --apply --no-backup|--no-backup', '|')]
    [TestCase('allow dry run', 'allow x.pas --fix-line 1 --fix-rule empty-then --apply --dry-run|--dry-run', '|')]
    [TestCase('rules disable dry run', 'rules disable empty-then --scope line --in x.pas --line 1 --dry-run|--dry-run', '|')]
    [TestCase('lint-all diff', 'lint-all --fix --apply --diff|--diff', '|')]
    [TestCase('repo gen-orm dry run', 'repo gen-orm --apply --dry-run|--dry-run', '|')]
    procedure Flag_Refused(const pCommand, pFlag: string);
    /// <summary>A flag the command obeys, or a run that writes nothing, is not refused.</summary>
    /// <param name="pCommand">The command line, words split by blanks.</param>
    [Test]
    [TestCase('safe-delete no gate', 'safe-delete --name A.B --apply --no-compile-gate')]
    [TestCase('safe-delete, nothing written', 'safe-delete --name A.B --plan --dry-run')]
    [TestCase('unwith builds anyway', 'unwith --apply --compile-gate')]
    [TestCase('unwith plan', 'unwith --plan --no-compile-gate')]
    [TestCase('document backup', 'document --unit x.pas --apply --no-backup')]
    [TestCase('format dry run', 'format x.pas --dry-run')]
    [TestCase('rename plan', 'rename --qname A.B --to C --plan --no-compile')]
    [TestCase('redundant-cast', 'lint --fix --fix-rule redundant-cast --apply --no-compile')]
    [TestCase('repo write-dfm dry run', 'repo write-dfm --apply --dry-run')]
    procedure Flag_Obeyed(const pCommand: string);
    /// <summary>No flag that the help of a command names is refused by that command.</summary>
    [Test] procedure Flag_HelpAgrees;
    /// <summary>A fix that does not build: "taken back", never "applied"; the file is as before; --json says taken-back.</summary>
    [Test] procedure Write_TakenBack;
    /// <summary>Two units, one fix does not build: "1 applied, 1 taken back", and the files say the same.</summary>
    [Test] procedure Write_OneOfTwo;
    /// <summary>A project that does not build before the write: "refused, not written".</summary>
    [Test] procedure Write_Refused;
    /// <summary>The counter example: a fix that builds is "applied", in the line, in --json and in the file.</summary>
    [Test] procedure Write_Applied;
    /// <summary>Lines reported for appends to arrays (none) and to strings (all), without an index and with one.</summary>
    [Test] procedure Concat_ArraysAreNoStrings;
    /// <summary>--rules-dir moves the word lists too: check-ast reports a name that only the shipped list knows.</summary>
    [Test] procedure RulesDir_WordList;
    /// <summary>A data file that the given folder lacks: stderr names the one that is read instead.</summary>
    /// <param name="pRule">The rule that reads it; '' = check-ast reads it.</param>
    /// <param name="pFile">The data file.</param>
    [Test]
    [TestCase('control classes', 'dfm-text-cut,visual-classes.json')]
    [TestCase('taint sinks', 'taint-sql-injection,taint-sinks.json')]
    [TestCase('exempt classes', 'form-object-without-field,form-object-without-field.exempt.txt')]
    [TestCase('enum sinks', 'enum-ordinal-persisted,enum-persist-sinks.txt')]
    [TestCase('labels', 'empty-then,compliance.json')]
    [TestCase('word list', ',builtin-symbols.txt')]
    procedure RulesDir_Missing(const pRule, pFile: string);
    /// <summary>The counter example: with the whole rules folder, or without the flag, nothing is said.</summary>
    [Test] procedure RulesDir_Complete;
    /// <summary>A format call that finds no formatter answers "not declined", whatever the record of the caller held before.</summary>
    [Test] procedure Format_NoFormatter_SaysNothingOfDeclined;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DRagLint.CLI.Common,
  DRagLint.CLI.WriteFlags,
  DRagLint.Format.Yadf,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.WorkDir;

// positive-control: concat-in-loop, pos-arguments-swapped, redundant-parentheses
const
  AREA       = 'v300tailsc';
  RULE_SWAP  = 'pos-arguments-swapped';
  RULE_PAREN = 'redundant-parentheses'; { a certain fix; that of RULE_SWAP is possible, so written because it is asked for by name }
  RULE_LOOP  = 'concat-in-loop';
  MAIN_UNIT  = 'AfUnit.pas';
  BAD_UNIT   = 'AfBad.pas';
  INDEX_FILE = 'p.sqlite';
  OWN_RULES  = 'ownrules';
  PROJECT    = 'AfDemo.dproj';
  REFUSAL    = 'cannot take ';
  GOOD_TEXT  = 'unit AfUnit;~interface~procedure RunAll;~implementation~function Has(const pText: string): Boolean;~begin~' +
    '  Result:= Pos(pText, '';'') > 0;~end;~procedure RunAll;~begin~  if Has(''a'') then Exit;~end;~end.~';
  PLAIN_TEXT = 'unit AfUnit;~interface~procedure RunAll;~implementation~function Twice(A: Integer): Integer;~begin~' +
    '  Result := ((A + A));~end;~procedure RunAll;~begin~  if Twice(1) > 0 then Exit;~end;~end.~';
  TAKEN_BACK = '0 suggestion; possible fixes of this run: taken back, the file is as before';
  { the exchange of the two arguments does not compile: EndsStr is a routine of this unit }
  BAD_TEXT   = 'unit %s;~interface~function Locate(pLen: Integer): Boolean;~procedure RunAll;~implementation~' +
    'function EndsStr(pCount: Integer; const pSep: string): Boolean;~begin~  Result:= pCount > Length(pSep);~end;~' +
    'function Locate(pLen: Integer): Boolean;~begin~  Result:= EndsStr(pLen, '';'');~end;~procedure RunAll;~begin~  if Locate(3) then Exit;~end;~end.~';
  WITH_UNIT  = 'unit Wi;~interface~implementation~procedure A(P: TObject);~begin~  with P do Free;~end;~end.~';
  PAREN_UNIT = 'unit Pa;~interface~function F(A, B: Integer): Integer;~implementation~function F(A, B: Integer): Integer;~begin~  Result := ((A + B));~end;~end.~';
  OTHER_UNIT = 'unit Other;~interface~type~  TFarRows = array of Integer;~  TFar = class~  protected~    FFar: TFarRows;~    FFarText: string;~  end;~' +
    'function FarRows(N: Integer): TFarRows;~implementation~function FarRows(N: Integer): TFarRows;~begin~  Result:= nil;~end;~end.~';
  { ARRAY / TEXT at the end of a line: what is appended there; FAR = an array only the index knows }
  LOOP_UNIT  = 'unit Lo;~interface~uses SysUtils, Types, Other;~type~  TRow = record A: Integer; end;~  TRows = array of TRow;~  TMore = TRows;~' +
    '  TBox = class(TFar)~  private~    FRows: TMore;~    FText: string;~    function Some(N: Integer): TRows;~    function Say(N: Integer): string;~' +
    '    procedure Go(N: Integer; const L: TRows);~  end;~implementation~var~  GRows: TRows;~  GText: string;~' +
    'function TBox.Some(N: Integer): TRows;~begin~  Result:= nil;~end;~function TBox.Say(N: Integer): string;~begin~  Result:= '''';~end;~' +
    'procedure TBox.Go(N: Integer; const L: TRows);~var~  Rows: TRows;~  Parts: TStringDynArray;~  Text: string;~  Job: TProc;~begin~' +
    '  while N > 0 do~  begin~    Dec(N);~' +
    '    Rows:= Rows + [L[0]]; // ARRAY~    Rows:= Rows + L; // ARRAY~    Rows:= Rows + L + Some(N); // ARRAY~    Parts:= Parts + SplitString(Text, '',''); // ARRAY~' +
    '    FRows:= FRows + L; // ARRAY~    GRows:= GRows + Some(N); // ARRAY~    FFar:= FFar + FarRows(N); // FAR~' +
    '    Text:= Text + Say(N); // TEXT~    FText:= FText + Say(N); // TEXT~    GText:= GText + Say(N); // TEXT~    FFarText:= FFarText + ''x''; // TEXT~' +
    '  end;~  var Found:= Some(1);~  while N < 9 do Found:= Found + Some(N); // ARRAY~  var Line:= Say(1);~  while N < 9 do Line:= Line + Say(N); // TEXT~' +
    '  Job:= procedure~    begin~      while N < 9 do Rows:= Rows + L; // ARRAY~      while N < 9 do Text:= Text + Say(N); // TEXT~    end;~end;~end.~';

procedure TDLV300TailsCTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLV300TailsCTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLV300TailsCTest.PathOf(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLV300TailsCTest.Put(const pName, pText: string);
begin
  TFile.WriteAllText(PathOf(pName), pText.Replace('~', #13#10), TEncoding.ASCII);
end;

function TDLV300TailsCTest.TextOf(const pName: string): string;
begin
  Result:= TFile.ReadAllText(PathOf(pName));
end;

procedure TDLV300TailsCTest.Index;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['index', '--project', PathOf(PROJECT), '--db', PathOf(INDEX_FILE), '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.StdOut + Run.StdErr);
end;

{ The demo project of the v166 fixtures around one unit, indexed. }
procedure TDLV300TailsCTest.PutProject(const pMain: string);
begin
  for var Name: string in ['AfDemo.dpr', PROJECT] do
    TFile.Copy(TDLPaths.Repo('tests\fixtures\v166\autofix\' + Name), PathOf(Name));
  Put(MAIN_UNIT, pMain);
  Index;
end;

{ lint-all --fix --apply of one rule through the compile gate; both streams. }
function TDLV300TailsCTest.FixAll(const pRule: string; const pMore: array of string): string;
begin
  var Args: TArray<string>:= ['lint-all', '--db', PathOf(INDEX_FILE), '--project', PathOf(PROJECT), '--rule', pRule, '--enable', pRule,
    '--library-db', 'none', '--fix', '--fix-rule', pRule, '--apply', '--no-backup'];
  for var More: string in pMore do Args:= Args + [More];
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference is the held compiler slot
  var Run: TDLRunResult:= TDLEngine.Run(Args, FWork);
  Held:= nil;
  Result:= Run.StdOut + #13#10 + Run.StdErr;
end;

{ The words behind the lines concat-in-loop reports in Lo.pas, in order. }
function TDLV300TailsCTest.LinesOf(const pMore: array of string): string;
begin
  var Args: TArray<string>:= ['lint', PathOf('Lo.pas'), '--rule', RULE_LOOP, '--json'];
  for var More: string in pMore do Args:= Args + [More];
  var Source: TArray<string>:= TFile.ReadAllLines(PathOf('Lo.pas'));
  var Seen: TArray<string>:= nil;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(Args, FWork).StdOut);
  try
    for var Row: TJSONValue in Root as TJSONArray do
    begin
      var Line: string:= Source[Row.GetValue<Integer>('start_line') - 1];
      Seen:= Seen + [if Line.Contains('// TEXT') then 'T' else '[' + Line.Trim + ']'];
    end;
  finally
    Root.Free;
  end;
  Result:= string.Join('', Seen);
end;

procedure TDLV300TailsCTest.Unwith_NoCompileGate;
begin
  Put('Wi.pas', WITH_UNIT);
  Put('Wi.dpr', 'program Wi;~uses Wi in ''Wi.pas'';~begin~end.~');
  var Before: string:= TextOf('Wi.pas');
  TDLEngine.Run(['index', FWork, '--db', PathOf(INDEX_FILE)], FWork);
  var Run: TDLRunResult:= TDLEngine.Run(['unwith', '--in', PathOf('Wi.pas'), '--apply', '--no-compile-gate', '--db', PathOf(INDEX_FILE),
    '--project', PathOf('Wi.dpr'), '--library-db', 'none'], FWork);
  Assert.AreEqual(2, Run.ExitCode, Run.StdOut + Run.StdErr);
  Assert.Contains(Run.StdErr, 'unwith cannot take --no-compile-gate: every applied rewrite is built. Nothing written');
  Assert.AreEqual(Before, TextOf('Wi.pas'));
end;

procedure TDLV300TailsCTest.Lint_DryRunWithApply;
begin
  Put('Pa.pas', PAREN_UNIT);
  var Before: string:= TextOf('Pa.pas');
  var Run: TDLRunResult:= TDLEngine.Run(['lint', PathOf('Pa.pas'), '--fix', '--apply', '--no-backup', '--dry-run'], FWork);
  Assert.AreEqual(Before, TextOf('Pa.pas'), 'the file');
  Assert.AreEqual(2, Run.ExitCode, Run.StdOut + Run.StdErr);
  Assert.Contains(Run.StdErr, 'lint cannot take --dry-run');
  Run:= TDLEngine.Run(['lint', PathOf('Pa.pas'), '--fix', '--dry-run'], FWork);
  Assert.Contains(Run.StdOut, 'fix: 1 certain (dry run)');
end;

procedure TDLV300TailsCTest.Flag_Refused(const pCommand, pFlag: string);
begin
  var Run: TDLRunResult:= TDLEngine.Run(pCommand.Split([' ']), FWork);
  Assert.AreEqual(2, Run.ExitCode, Run.StdOut + Run.StdErr);
  Assert.Contains(Run.StdErr, REFUSAL + pFlag + ':');
end;

procedure TDLV300TailsCTest.Flag_Obeyed(const pCommand: string);
begin
  var Run: TDLRunResult:= TDLEngine.Run(pCommand.Split([' ']), FWork);
  Assert.IsFalse((Run.StdOut + Run.StdErr).Contains(REFUSAL + '--'), Run.StdOut + Run.StdErr);
end;

procedure TDLV300TailsCTest.Flag_HelpAgrees;
begin
  var Named: Integer:= 0;
  var Usage: TRegEx:= TRegEx.Create('^\s+drag-lint ([\w-]+) (\w[\w-]*)?.*--apply');
  var NoCompile: TRegEx:= TRegEx.Create('--no-compile(?!-)');
  for var Line: string in TDLEngine.Run(['--help'], FWork).StdOut.Split([#10]) do
  begin
    var Use: TMatch:= Usage.Match(Line);
    if not Use.Success then Continue;
    var Args: TArgs:= Default(TArgs);
    Args.Command:= Use.Groups[1].Value;
    Args.SubCommand:= if Use.Groups.Count > 2 then Use.Groups[2].Value else '';
    Args.Apply:= True;
    Args.Fix:= Line.Contains('--fix');
    if Line.Contains('redundant-cast') then Args.FixRule:= 'redundant-cast';
    Args.NoBackup:= Line.Contains('--no-backup');
    Args.NoCompile:= NoCompile.IsMatch(Line);
    Args.CompileGate:= Line.Contains('--compile-gate');
    Args.NoCompileGate:= Line.Contains('--no-compile-gate');
    Args.CycleRsVars:= if Line.Contains('--rsvars') then 'x' else '';
    Args.CycleBuildTimeout:= if Line.Contains('--build-timeout') then '1' else '';
    if Args.NoBackup then Inc(Named);
    Assert.AreEqual('', IgnoredWriteFlag(Args), Line.Trim);
  end;
  Assert.IsTrue(Named > 0, 'the help was read');
end;

procedure TDLV300TailsCTest.Write_TakenBack;
begin
  PutProject(Format(BAD_TEXT, ['AfUnit']));
  var Before: string:= TextOf(MAIN_UNIT);
  var Said: string:= FixAll(RULE_SWAP, []);
  Assert.Contains(Said, 'REFUSED (compile-error)');
  Assert.Contains(Said, TAKEN_BACK);
  Assert.IsFalse(Said.Contains('(applied)'), Said);
  Assert.AreEqual(Before, TextOf(MAIN_UNIT));
  Said:= FixAll(RULE_SWAP, ['--json']);
  Assert.Contains(Said, TAKEN_BACK);
  Assert.IsTrue(TRegEx.IsMatch(Said, '"applied":\s*false,\s*"write_state":\s*"taken-back"'), Said);
end;

procedure TDLV300TailsCTest.Write_OneOfTwo;
begin
  Put(BAD_UNIT, Format(BAD_TEXT, ['AfBad']));
  PutProject(GOOD_TEXT);
  { the program uses both: a unit that uses the bad one would be named by F2063 and left out too }
  Put('AfDemo.dpr', 'program AfDemo;~{$APPTYPE CONSOLE}~uses AfBad in ''AfBad.pas'', AfUnit in ''AfUnit.pas'';~begin~  AfUnit.RunAll;~end.~');
  Index;
  var Before: string:= TextOf(BAD_UNIT);
  var Said: string:= FixAll(RULE_SWAP, []);
  Assert.Contains(Said, 'possible fixes of this run: 1 applied, 1 taken back, the file is as before');
  Assert.AreEqual(Before, TextOf(BAD_UNIT));
  Assert.Contains(TextOf(MAIN_UNIT), 'Pos('';'', pText)');
end;

procedure TDLV300TailsCTest.Write_Refused;
begin
  PutProject(PLAIN_TEXT);
  Put('AfDemo.dpr', 'program AfDemo;~{$APPTYPE CONSOLE}~uses AfUnit in ''AfUnit.pas'';~begin~  NoSuchRoutine;~end.~');
  var Before: string:= TextOf(MAIN_UNIT);
  var Said: string:= FixAll(RULE_PAREN, []);
  Assert.Contains(Said, 'fix: 1 certain (refused, not written)');
  Assert.AreEqual(Before, TextOf(MAIN_UNIT));
end;

procedure TDLV300TailsCTest.Write_Applied;
begin
  PutProject(PLAIN_TEXT);
  var Said: string:= FixAll(RULE_PAREN, ['--json']);
  Assert.Contains(Said, 'fix: 1 certain (applied), 0 possible, 0 suggestion');
  Assert.IsTrue(TRegEx.IsMatch(Said, '"applied":\s*true,\s*"write_state":\s*"applied"'), Said);
  Assert.IsFalse(TextOf(MAIN_UNIT).Contains('((A + A))'), TextOf(MAIN_UNIT));
end;
procedure TDLV300TailsCTest.Concat_ArraysAreNoStrings;
const
  ALL_TEXTS = 'TTTTTT';
begin
  Put('Other.pas', OTHER_UNIT);
  Put('Lo.pas', LOOP_UNIT);
  { an array type of another unit is unknown there }
  Assert.AreEqual(ALL_TEXTS, LinesOf([]).Replace('[FFar:= FFar + FarRows(N); // FAR]', ''), 'without an index');
  TDLEngine.Run(['index', FWork, '--db', PathOf(INDEX_FILE), '--library-db', 'none'], FWork);
  Assert.AreEqual(ALL_TEXTS, LinesOf(['--db', PathOf(INDEX_FILE), '--library-db', 'none']), 'with the index');
end;

{ A form with a label, its unit and the index of both. }
procedure TDLV300TailsCTest.PutForm;
begin
  Put('Fo.pas', 'unit Fo;~interface~uses Forms, StdCtrls;~type~  TFo = class(TForm)~    Lab: TLabel;~  end;~implementation~{$R *.dfm}~end.~');
  Put('Fo.dfm', 'object Fo: TFo~  object Lab: TLabel~    Caption = ''x''~  end~end~');
  TDLEngine.Run(['index', FWork, '--db', PathOf(INDEX_FILE)], FWork);
end;

{ Both streams of lint-all with one rule, or of check-ast. }
function TDLV300TailsCTest.SaidWith(const pRule: string; const pMore: array of string): string;
begin
  var Args: TArray<string>:= ['check-ast', PathOf('Fo.pas'), '--db', PathOf(INDEX_FILE)];
  if pRule <> '' then Args:= ['lint-all', '--db', PathOf(INDEX_FILE), '--rule', pRule, '--enable', pRule, '--library-db', 'none', '--no-reindex'];
  for var More: string in pMore do Args:= Args + [More];
  var Run: TDLRunResult:= TDLEngine.Run(Args, FWork);
  Result:= Run.StdOut + #13#10 + Run.StdErr;
end;

procedure TDLV300TailsCTest.RulesDir_WordList;
const
  UNKNOWN = '"TLabel" not found';
begin
  PutForm;
  Assert.DoesNotContain(SaidWith('', []), UNKNOWN);
  TDirectory.CreateDirectory(PathOf(OWN_RULES));
  Put(OWN_RULES + '\builtin-symbols.txt', 'TForm~');
  Assert.Contains(SaidWith('', ['--rules-dir', PathOf(OWN_RULES)]), UNKNOWN);
end;

procedure TDLV300TailsCTest.RulesDir_Missing(const pRule, pFile: string);
begin
  PutForm;
  TDirectory.CreateDirectory(PathOf(OWN_RULES));
  var Said: string:= SaidWith(pRule, ['--rules-dir', PathOf(OWN_RULES)]);
  Assert.IsTrue(TRegEx.IsMatch(Said, 'note: ' + TRegEx.Escape(pFile) + ' is not in \S+' + OWN_RULES + '; .+\\rules\\' + TRegEx.Escape(pFile) + ' is used'), Said);
end;

procedure TDLV300TailsCTest.RulesDir_Complete;
begin
  PutForm;
  for var Rule: string in ['', 'dfm-text-cut'] do
  begin
    Assert.DoesNotContain(SaidWith(Rule, []), ' is not in ');
    Assert.DoesNotContain(SaidWith(Rule, ['--rules-dir', TDLPaths.Repo('rules')]), ' is not in ');
  end;
end;

procedure TDLV300TailsCTest.Format_NoFormatter_SaysNothingOfDeclined;
var
  Res: TFormatResult;
begin
  Put('Pa.pas', PAREN_UNIT);
  { what the record held before the call }
  Res.Declined:= True;
  Res:= TYadfFormatter.Format(PathOf('Pa.pas'), PathOf('no-such-yadf.exe'));
  Assert.IsFalse(Res.Success);
  Assert.IsFalse(Res.Declined, 'nothing ran, so nothing was declined');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300TailsCTest);

end.