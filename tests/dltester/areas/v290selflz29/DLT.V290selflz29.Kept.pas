unit DLT.V290selflz29.Kept;

/// <summary>2.9 SELFLZ29: faults that the self-check of drag-lint found in its own source. Analysis objects and strings that were
/// never released; tick counts of the plugin that raise once Windows has run 49.7 days; is-never-true on an ancestor whose name
/// several library units declare.</summary>
/// <remarks>Category v290selflz29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Memory the engine keeps after a call, and two rules of source text.</summary>
  [TestFixture]
  [Category('v290selflz29')]
  TDLV290SelfLz29Test = class
  strict private
    FWork: string;
    procedure Put(const pName, pText: string);
    procedure Run(const pArguments: TArray<string>);
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A flow analysis lets go of the source text of the unit when it is done.</summary>
    /// <param name="pAnalysis">live = LiveAfterItem, out = OutParamCandidates, zero = division-by-zero-flow.</param>
    [Test]
    [TestCase('Liveness', 'live')]
    [TestCase('OutParams', 'out')]
    [TestCase('DivisionByZero', 'zero')]
    procedure Analysis_ReleasesTheSource(const pAnalysis: string);
    /// <summary>A doc comment parsed into a record that was used before releases the text of the comment before.</summary>
    /// <param name="pKind">The parser: xml, pas, line, loose.</param>
    [Test]
    [TestCase('Xml', 'xml')]
    [TestCase('PasDoc', 'pas')]
    [TestCase('OneLine', 'line')]
    [TestCase('Loose', 'loose')]
    procedure DocComment_ReleasesTheOldText(const pKind: string);
    /// <summary>A line on the engine's stderr that is no UTF-8 is read as ANSI text; the lines after it still arrive.</summary>
    [Test] procedure Stderr_SurvivesAnAnsiByte;
    /// <summary>The output of a child process keeps its text when one byte of it is no UTF-8.</summary>
    /// <param name="pStreaming">True = line by line, False = the whole output at the end.</param>
    [Test]
    [TestCase('Whole', 'False')]
    [TestCase('LineByLine', 'True')]
    procedure ChildOutput_SurvivesAnAnsiByte(pStreaming: Boolean);
    /// <summary>A form source created in the call of AddForm is freed after it: it holds the form editor of the IDE.</summary>
    [Test] procedure GhostForm_IsReleased;
    /// <summary>No unit of the plugin measures time with the 32-bit tick count: the package is compiled with overflow checks, and the
    /// difference raises after the counter starts again.</summary>
    [Test] procedure Plugin_MeasuresTimeWith64Bits;
    /// <summary>C is TToggle, where TToggle descends from a TPanel that two library units declare: silent when one of them leads to the
    /// class of C, reported when none does.</summary>
    [Test] procedure NeverTrue_WeighsEveryLibraryAncestor;
    /// <summary>The two units that only link others keep their lists: every language server feature that registers itself, and the
    /// chart questions of the Delphi producer. A clean-up of "unused" units took both lists away once.</summary>
    [Test] procedure ListUnits_NameWhatRegistersItself;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  System.SyncObjs,
  Winapi.Windows,
  TreeSitterLib,
  TreeSitter,
  DRagLint.Analysis.Cfg,
  DRagLint.Analysis.DataFlow,
  DRagLint.Analysis.Flow.Lattices,
  DRagLint.Analysis.Liveness,
  DRagLint.Analysis.OutParams,
  DRagLint.Core.Model,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Parser.DocComments,
  DRagLint.V165.DivZeroFlow,
  DragLint.Plugin.GhostDfm,
  DragLint.Plugin.LspStderr,
  DragLint.Plugin.ProcRun,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

// positive-control: is-never-true
const
  AREA = 'v290selflz29';
  RULE_NEVER = 'is-never-true';
  FLOW_UNIT = 'unit U;~interface~implementation~procedure P(var A: Integer);~var V, W: Integer;~begin~  A := 2;~  V := 0;~  W := A div V;~' +
    '  Writeln(W);~end;~end.~';
  { TPanel and TBox are declared twice in the library; only one TPanel is a TControl, no TBox is one }
  LIB_VCL = 'unit VclPart;~interface~type~  TControl = class~  end;~  TPanel = class(TControl)~  end;~  TBox = class~' +
    '  end;~implementation~end.~';
  LIB_FMX = 'unit FmxPart;~interface~type~  TPanel = class~  end;~  TBox = class~  end;~implementation~end.~';
  USER_UNIT = 'unit User1;~interface~uses VclPart;~type~  TToggle = class(TPanel)~  end;~  TCrate = class(TBox)~  end;~' +
    'function IsToggle(C: TControl): Boolean;~function IsCrate(C: TControl): Boolean;~implementation~' +
    'function IsToggle(C: TControl): Boolean;~begin~  Result := C is TToggle;~end;~' +
    'function IsCrate(C: TControl): Boolean;~begin~  Result := C is TCrate;~end;~end.~';
  LINE_OF_CRATE = '18';
  ANSI_LINE: RawByteString = 'one'#13#10'gr'#$FC'n'#13#10'last'#13#10; { FC = u with two dots in Windows-1252, no UTF-8 }
  ANSI_READ = 'one|gr'#$FC'n|last';
  WAIT_MS = 10000;
  PROGRAM_TEXT = 'program P;~uses~  User1 in ''User1.pas'';~begin~end.~';

type
  { An unchanged form that counts how many of its kind exist. }
  TQuietForm = class(TInterfacedObject, IGhostFormSource)
  strict private
    FLiving: PInteger;
  public
    constructor Create(pLiving: PInteger);
    destructor Destroy; override;
    function DfmPath: string;
    function PasPath: string;
    function IsModified: Boolean;
    function DfmText: string;
    function PasBytes: TBytes;
  end;

constructor TQuietForm.Create(pLiving: PInteger);
begin
  inherited Create;
  FLiving:= pLiving;
  Inc(FLiving^);
end;

destructor TQuietForm.Destroy;
begin
  Dec(FLiving^);
  inherited;
end;

function TQuietForm.DfmPath: string;
begin
  Result:= '';
end;

function TQuietForm.PasPath: string;
begin
  Result:= '';
end;

function TQuietForm.IsModified: Boolean;
begin
  Result:= False;
end;

function TQuietForm.DfmText: string;
begin
  Result:= '';
end;

function TQuietForm.PasBytes: TBytes;
begin
  Result:= nil;
end;

{ How many variables hold the array. }
function HoldersOf(const pBytes: TBytes): Integer;
begin
  Result:= PInteger(NativeUInt(Pointer(pBytes)) - SizeOf(NativeInt) - SizeOf(Integer))^;
end;

procedure TDLV290SelfLz29Test.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLV290SelfLz29Test.TearDown;
begin
  TAstParseCache.Clear;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV290SelfLz29Test.Put(const pName, pText: string);
begin
  var Path: string:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Path));
  TFile.WriteAllText(Path, pText.Replace('~', #13#10), TEncoding.ASCII);
end;

procedure TDLV290SelfLz29Test.Run(const pArguments: TArray<string>);
begin
  var Answer: TDLRunResult:= TDLEngine.Run(pArguments, FWork);
  Assert.AreEqual(0, Integer(Answer.ExitCode), string.Join(' ', pArguments) + sLineBreak + Answer.StdOut + Answer.StdErr);
end;

procedure TDLV290SelfLz29Test.Analysis_ReleasesTheSource(const pAnalysis: string);
begin
  Put('U.pas', FLOW_UNIT);
  var Parsed: TParsedFile:= TAstParseCache.Get(TPath.Combine(FWork, 'U.pas'));
  var Source: TBytes:= Copy(Parsed.Src);
  Assert.AreEqual(1, HoldersOf(Source), 'before');
  if pAnalysis = 'out' then
    Assert.AreEqual<NativeInt>(1, Length(OutParamCandidates(Parsed.Tree.RootNode, Source)), 'the parameter A is written first')
  else if pAnalysis = 'zero' then
    Assert.AreEqual<NativeInt>(1, Length(TDivZeroFlowChecks.Check('U.pas', Source, Parsed.Tree.RootNode)), 'V is zero')
  else
  begin
    var Routine: TTSNode:= CfgFindProcs(Parsed.Tree.RootNode)[0];
    var Graph: TCfg:= TCfgBuilder.Build(Routine, Source);
    try
      var Vars: TRoutineVarTable:= TRoutineVarTable.Build(Routine, Source);
      try
        for var Block: TCfgBlock in Graph.Blocks do
          if Block.Items.Count > 0 then
            Assert.AreEqual<NativeInt>(Vars.Count, Length(LiveAfterItem(Graph, Vars, Source, Block.Index, 0)));
      finally
        Vars.Free;
      end;
    finally
      Graph.Free;
    end;
  end;
  Assert.AreEqual(1, HoldersOf(Source), 'after the analysis only this test holds the source');
end;

procedure TDLV290SelfLz29Test.DocComment_ReleasesTheOldText(const pKind: string);
begin
  var Doc: TParsedDoc:= Default(TParsedDoc);
  var Old: string:= StringOfChar('x', FWork.Length); { on the heap, not a literal }
  Doc.Summary:= Old;
  Assert.AreEqual(2, StringRefCount(Old), 'before');
  if pKind = 'xml' then Doc:= TDocCommentParser.ParseXmlDoc('/// <summary>New.</summary>')
  else if pKind = 'pas' then Doc:= TDocCommentParser.ParsePasDoc('{** New. }')
  else if pKind = 'line' then Doc:= TDocCommentParser.ParseOneline('/// New.')
  else Doc:= TDocCommentParser.ParseLoose('// New.');
  Assert.AreEqual(1, StringRefCount(Old), 'the record let go of the old text');
  Assert.Contains(Doc.Summary, 'New');
end;

procedure TDLV290SelfLz29Test.Stderr_SurvivesAnAnsiByte;
begin
  var ReadEnd, WriteEnd: THandle;
  Win32Check(CreatePipe(ReadEnd, WriteEnd, nil, 0));
  var Lines: string:= '';
  var Drainer: TLspStderrDrainer:= TLspStderrDrainer.Create(ReadEnd,
    procedure(pLine: string)
    begin
      Lines:= Lines + (if Lines = '' then '' else '|') + pLine;
    end);
  try
    var Written: DWORD;
    Win32Check(WriteFile(WriteEnd, ANSI_LINE[1], Length(ANSI_LINE), Written, nil));
    CloseHandle(WriteEnd); { the thread reads what is there, then ends }
    Assert.AreEqual<Cardinal>(WAIT_OBJECT_0, WaitForSingleObject(Drainer.Handle, WAIT_MS));
  finally
    Drainer.Free;
    CloseHandle(ReadEnd);
  end;
  Assert.AreEqual(ANSI_READ, Lines);
end;

procedure TDLV290SelfLz29Test.ChildOutput_SurvivesAnAnsiByte(pStreaming: Boolean);
begin
  var Name: string:= TPath.Combine(FWork, 'ansi.txt');
  TFile.WriteAllBytes(Name, BytesOf(ANSI_LINE));
  var Command: string:= 'cmd.exe /c type "' + Name + '"';
  var Text: string:= '';
  if pStreaming then
  begin
    var Code: Integer;
    Assert.IsTrue(RunCaptureStreaming(Command,
      procedure(pLine: string)
      begin
        Text:= Text + pLine.TrimRight + sLineBreak;
      end, Code, WAIT_MS));
  end
  else Assert.AreEqual(0, RunCaptureStdout(Command, Text, WAIT_MS));
  Assert.AreEqual(ANSI_READ, Text.Trim.Replace(sLineBreak, '|'));
end;

procedure TDLV290SelfLz29Test.GhostForm_IsReleased;
begin
  var Living: Integer:= 0;
  var Manifest: TGhostOverlayManifest:= TGhostOverlayManifest.Create;
  try
    Assert.AreEqual(0, Manifest.AddForm(TQuietForm.Create(@Living)));
    Assert.AreEqual(0, Living, 'living form sources after the call');
  finally
    Manifest.Free;
  end;
end;

procedure TDLV290SelfLz29Test.Plugin_MeasuresTimeWith64Bits;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('src\delphi-plugin'), '*.pas');
  Assert.IsTrue(Length(Files) > 50, 'the plugin sources are there');
  { the counter in the name of a temporary file is no measurement }
  var Measures: TRegEx:= TRegEx.Create('\bGetTickCount\b\s*(\(\s*\))?\s*-(?!wraparound)|:=\s*GetTickCount\b', [roIgnoreCase]);
  var Bad: string:= '';
  for var Name: string in Files do
  begin
    var Number: Integer:= 0;
    for var Line: string in TFile.ReadAllLines(Name) do
    begin
      Inc(Number);
      if Measures.IsMatch(Line) then
        Bad:= Bad + sLineBreak + TPath.GetFileName(Name) + ':' + Number.ToString + ' ' + Line.Trim;
    end;
  end;
  Assert.AreEqual('', Bad);
end;

procedure TDLV290SelfLz29Test.NeverTrue_WeighsEveryLibraryAncestor;
begin
  Put('lib\VclPart.pas', LIB_VCL);
  Put('lib\FmxPart.pas', LIB_FMX);
  Put('app\User1.pas', USER_UNIT);
  Put('app\P.dpr', PROGRAM_TEXT);
  Put('lint.json', '{}');
  var Lib: string:= TPath.Combine(FWork, 'lib.sqlite');
  var Db: string:= TPath.Combine(FWork, 'P.sqlite');
  Run(['index', TPath.Combine(FWork, 'lib'), '--db', Lib]);
  Run(['index', '--project', TPath.Combine(FWork, 'app\P.dpr'), '--db', Db, '--library-db', Lib]);
  var Found: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', Db, '--library-db', Lib, '--enable', RULE_NEVER, '--json',
    '--config', TPath.Combine(FWork, 'lint.json')], FWork).StdOut);
  Assert.IsTrue(Found.Parsed, 'lint gave no JSON');
  var Lines: string:= '';
  for var Item: TDLFinding in Found.Items do
    if Item.Rule = RULE_NEVER then Lines:= Trim(Lines + ' ' + Item.StartLine.ToString);
  Assert.AreEqual(LINE_OF_CRATE, Lines);
end;

{ the names in the uses clauses of a unit, comments left out, as |a|b| in lower case }
function UsedUnits(const pText: string): string;
begin
  Result:= '|';
  for var M: TMatch in TRegEx.Matches(TRegEx.Replace(pText, '\{[^}]*\}|//[^\r\n]*', ''), '\buses\b([^;]*);', [roIgnoreCase]) do
    for var Name: string in M.Groups[1].Value.Split([',']) do
      Result:= Result + Name.Trim.ToLower + '|';
end;

procedure TDLV290SelfLz29Test.ListUnits_NameWhatRegistersItself;
const
  MIN_FEATURES = 15;
  MIN_QUESTIONS = 25;
begin
  { positive control: a unit behind a comment mark is not named }
  Assert.AreEqual('|a|c|', UsedUnits('uses A {, B}, C; // uses D;'), 'the reader of the uses clause');
  var Named:= UsedUnits(TFile.ReadAllText(TDLPaths.Repo('src\lsp\DRagLint.LSP.Features.pas')));
  var Features:= 0;
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo('src\lsp'), 'DRagLint.LSP.Feature.*.pas') do
    if TRegEx.IsMatch(TFile.ReadAllText(FileName), '\binitialization\s[^;]*RegisterLspFeature\(', [roIgnoreCase]) then
    begin
      Inc(Features);
      Assert.Contains(Named, '|' + TPath.GetFileNameWithoutExtension(FileName).ToLower + '|', 'DRagLint.LSP.Features does not link it');
    end;
  Assert.IsTrue(Features >= MIN_FEATURES, 'only ' + Features.ToString + ' features found: the check looks at the wrong text');
  Named:= UsedUnits(TFile.ReadAllText(TDLPaths.Repo('src\charts\DRagLint.Charts.Producer.Delphi.pas')));
  var Questions:= TRegEx.Matches(Named, '\|(?=draglint\.charts\.q\.)').Count;
  Assert.IsTrue(Questions >= MIN_QUESTIONS, 'DRagLint.Charts.Producer.Delphi links only ' + Questions.ToString + ' chart questions');
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV290SelfLz29Test);

end.
