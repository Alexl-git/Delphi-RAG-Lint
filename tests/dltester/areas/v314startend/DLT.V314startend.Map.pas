unit DLT.V314startend.Map;

/// <summary>2.14 STARTEND314: the units and the order that `run-order` reports against the map file of the linker, for dcc32 and dcc64: small
/// programs without and with variants, and drag-lint itself.</summary>
/// <remarks>The linker writes the units in the order of the compiler's table of units; that was checked with programs that log themselves.
/// SysInit and System are left out of that order: the map names System first, the table SysInit, and RuntimeTable pins the table. Needs RAD Studio. Category v314startend.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The report against the map, unit by unit.</summary>
  [TestFixture]
  [Category('v314startend')]
  TDLTV314startendMapTest = class
  strict private
    FWork: string;
    function UnitsOfReport(const pProject, pSide, pPlatform: string; out pActive: TArray<string>; const pMore: TArray<string>): TArray<string>;
    procedure Compare(const pProject, pMap, pPlatform: string; const pMore: TArray<string>);
    procedure WriteUnit(const pName, pInterface, pBody: string);
    function Build(const pPlatform, pCommand, pMap: string; pMostMs: Cardinal): string;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A program with one small unit has no unit beside it, System and SysInit. On Win32 the report once listed 13 more, because
    /// the source of System names Variant.</summary>
    /// <param name="pPlatform">32 or 64.</param>
    [Test]
    [TestCase('win32', '32')]
    [TestCase('win64', '64')]
    procedure SmallProgram(const pPlatform: string);
    /// <summary>System.Variants comes before a unit that works with a variant, and last of all when the units only name the type; both
    /// without a word in a uses clause. A unit that names System.Variants itself has it before it. Both platforms.</summary>
    /// <param name="pInterface">What the unit declares in its interface.</param>
    /// <param name="pBody">Its implementation.</param>
    [Test]
    [TestCase('named', '-|uses System.Variants;', '|')]
    [TestCase('global', '-|var V: Variant;', '|')]
    [TestCase('global_interface', 'var V: Variant;|-', '|')]
    [TestCase('local', '-|procedure Go; var V: Variant; begin V:= 1; end;', '|')]
    [TestCase('local_unused', '-|procedure Go; var V: Variant; begin end;', '|')]
    [TestCase('parameter_only', '-|procedure Go(const pValue: Variant); begin end;', '|')]
    [TestCase('parameter_read', '-|procedure Go(const pValue: Variant); var S: string; begin S:= pValue; end;', '|')]
    [TestCase('parameter_passed_on', '-|procedure Go(const pValue: Variant); begin end; procedure Two(const pValue: Variant); begin Go(pValue); end;', '|')]
    [TestCase('argument_converted', '-|procedure Go(const pValue: Variant); begin end; procedure Two; begin Go(5); end;', '|')]
    [TestCase('argument_by_place', '-|procedure Put(const N: string; const V: Variant); begin end; procedure Two(const V: Variant); begin Put(''x'', V); end;', '|')]
    [TestCase('argument_out', '-|procedure Get(out V: OleVariant); begin end; procedure Two(out V: OleVariant); begin Get(V); end;', '|')]
    [TestCase('argument_pointer', '-|procedure Go(const V: Variant); begin end; procedure Two(P: PVariant); begin Go(P^); end;', '|')]
    [TestCase('same_name_elsewhere', '-|procedure Go(const pValue: Variant); begin end; procedure Two(pValue: Integer); begin pValue:= 5; end;', '|')]
    [TestCase('result', '-|function Get: Variant; begin Result:= 1; end;', '|')]
    [TestCase('field_only', 'type TC = class FV: Variant; end;|-', '|')]
    [TestCase('field_written', 'type TC = class FV: Variant; procedure Put; end;|procedure TC.Put; begin FV:= 1; end;', '|')]
    [TestCase('array_of_variant', '-|var V: array[0..1] of Variant;', '|')]
    [TestCase('array_element_written', '-|procedure Go(A: TArray<Variant>); begin A[0]:= 5; end;', '|')]
    [TestCase('pointer_cast_read', '-|procedure Go(P: Pointer); var S: string; begin S:= PVariant(P)^; end;', '|')]
    [TestCase('address_taken', '-|procedure Go(const V: Variant); var P: PVariant; begin P:= @V; if P = nil then Writeln(1); end;', '|')]
    [TestCase('pointer_read', '-|procedure Go(P: PVariant); var S: string; begin S:= P^; end;', '|')]
    [TestCase('pointer_type_only', '-|procedure Go(P: Pointer); begin Writeln(PVariant(P) = nil); end;', '|')]
    procedure PlaceOfVariants(const pInterface, pBody: string);
    /// <summary>The table of units that System.InitUnits walks, read by the running program: the report has its order, and SysInit, not
    /// System, starts first and ends last on both platforms. The program logs the finalizations of both.</summary>
    /// <param name="pPlatform">32 or 64.</param>
    [Test]
    [TestCase('win32', '32')]
    [TestCase('win64', '64')]
    procedure RuntimeTable(const pPlatform: string);
    /// <summary>drag-lint itself: every unit with an initialization or finalization, and the place of every unit.</summary>
    /// <param name="pPlatform">32 or 64.</param>
    [Test]
    [TestCase('win32', '32')]
    [TestCase('win64', '64')]
    procedure DragLint(const pPlatform: string);
  end;

implementation

uses
  System.SysUtils, System.Classes, System.StrUtils, System.IOUtils, System.JSON, System.Generics.Collections, System.RegularExpressions,
  DLT.Compiler, DLT.Engine, DLT.Paths, DLT.Process, DLT.WorkDir;

const
  NL = #13#10;
  SMALL_MS = 240_000;
  BIG_MS = 1_800_000;
  PLATFORMS: array [0..1] of string = ('32', '64');
  { the map names them in the other order than the table of the running program }
  RUNTIME_UNITS: TArray<string> = ['System', 'SysInit'];

procedure TDLTV314startendMapTest.Setup;
begin
  FWork:= TDLWorkDir.New('startendmap');
end;

procedure TDLTV314startendMapTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV314startendMapTest.WriteUnit(const pName, pInterface, pBody: string);
begin
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, pName + '.pas'), 'unit ' + pName + ';' + NL + 'interface' + NL + pInterface + NL + 'implementation' + NL + pBody + NL +
    'initialization' + NL + '  Writeln(''' + pName + ''');' + NL + 'finalization' + NL + '  Writeln(''' + pName + ''');' + NL + 'end.' + NL);
end;

{ Runs a build command with the environment of RAD Studio; the map file is its proof. }
function TDLTV314startendMapTest.Build(const pPlatform, pCommand, pMap: string; pMostMs: Cardinal): string;
begin
  var Batch: string:= TPath.Combine(FWork, 'b' + pPlatform + '.bat');
  TDLWorkDir.WriteAsciiCrlf(Batch, '@echo off'#13#10 + StudioCall + #13#10 + pCommand + #13#10);
  var Built: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Batch], FWork, pMostMs);
  Assert.IsTrue(TFile.Exists(pMap), 'no map: ' + Built.StdOut);
  Result:= pMap;
end;

{ The units of the map, in its order. Those without code in the program are not in it. Reads the table of segments only: the map of a large
  program has more than 100 MB. }
function UnitsOfMap(const pMap: string): TArray<string>;
begin
  Result:= nil;
  var Known: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Reader: TStreamReader:= TStreamReader.Create(pMap, TEncoding.ANSI);
  try
    var Line: string:= '';
    while not Reader.EndOfStream and not Line.TrimLeft.StartsWith('Address') do
    begin
      Line:= Reader.ReadLine;
      var Hit: TMatch:= TRegEx.Match(Line, 'C=CODE\s.*\sM=(\S+)');
      if Hit.Success and Known.TryAdd(Hit.Groups[1].Value, True) then Result:= Result + [Hit.Groups[1].Value];
    end;
  finally
    Reader.Free;
    Known.Free;
  end;
end;
function Without(const pUnits, pLeftOut: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var Out_: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Name: string in pLeftOut do Out_.AddOrSetValue(LowerCase(Name), True);
    for var Name: string in pUnits do
      if not Out_.ContainsKey(LowerCase(Name)) then Result:= Result + [Name];
  finally
    Out_.Free;
  end;
end;

{ The units of a report, first initialized first. pActive = those with a section that runs. }
function TDLTV314startendMapTest.UnitsOfReport(const pProject, pSide, pPlatform: string; out pActive: TArray<string>;
  const pMore: TArray<string>): TArray<string>;
begin
  Result:= nil;
  pActive:= nil;
  var Args: TArray<string>:= ['run-order', pSide, '--project', pProject, '--platform', 'win' + pPlatform, '--json'];
  Args:= Args + pMore;
  var R: TDLRunResult:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    for var Name: TJSONValue in Root.GetValue<TJSONArray>('units') do Result:= Result + [Name.Value];
    for var Step: TJSONValue in Root.GetValue<TJSONArray>('steps') do
    begin
      var IsKnown: Boolean:= Step.GetValue<Boolean>('content_known');
      if IsKnown and MatchText(Step.GetValue<string>('kind'), ['initialization', 'finalization']) then
        pActive:= pActive + [Step.GetValue<string>('unit')];
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLTV314startendMapTest.Compare(const pProject, pMap, pPlatform: string; const pMore: TArray<string>);

  procedure CompareSide(const pSide: string; const pMapped: TArray<string>);
  var
    Listed, Active: TArray<string>;
  begin
    Listed:= UnitsOfReport(pProject, pSide, pPlatform, Active, pMore);
    var Case_: string:= Format('win%s %s: ', [pPlatform, pSide]);
    Assert.AreEqual('', string.Join(' ', Without(Active, pMapped)), Case_ + 'steps of units that are not in the program');
    Assert.AreEqual('', string.Join(' ', Without(pMapped, Listed + [ChangeFileExt(ExtractFileName(pProject), '').Replace('-', '_')])), Case_ + 'units of the program that the report lacks');
    var Common: TArray<string>:= Without(Listed, Without(Listed, pMapped) + RUNTIME_UNITS);
    Assert.AreEqual(string.Join(' ', Without(pMapped, Without(pMapped, Listed) + RUNTIME_UNITS)), string.Join(' ', Common), True, Case_ + 'order');
  end;

begin
  var Mapped: TArray<string>:= UnitsOfMap(pMap);
  Assert.IsTrue(Length(Mapped) > 2, 'the map has no units');
  CompareSide('start', Mapped);
  CompareSide('end', Mapped);
end;

procedure TDLTV314startendMapTest.SmallProgram(const pPlatform: string);
const
  UNITS_IN_ALL = 4;
begin
  WriteUnit('uFar', '', '');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'P.dpr'), 'program P;' + NL + '{$APPTYPE CONSOLE}' + NL + 'uses uFar;' + NL + 'begin' + NL + 'end.' + NL);
  var Map: string:= Build(pPlatform, Format('cd /d "%s"'#13#10'dcc%s -B -Q -GD P.dpr', [FWork, pPlatform]), TPath.Combine(FWork, 'P.map'), SMALL_MS);
  Assert.AreEqual<Integer>(UNITS_IN_ALL, Length(UnitsOfMap(Map)), 'System, SysInit, uFar, P');
  Compare(TPath.Combine(FWork, 'P.dpr'), Map, pPlatform, []);
end;

procedure TDLTV314startendMapTest.PlaceOfVariants(const pInterface, pBody: string);
begin
  WriteUnit('uFirst', '', '');
  WriteUnit('uCase', pInterface.Replace('-', ''), if pBody = '-' then '' else pBody);
  WriteUnit('uLast', '', '');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'P.dpr'), 'program P;' + NL + '{$APPTYPE CONSOLE}' + NL + 'uses uFirst, uCase, uLast;' + NL + 'begin' + NL + 'end.' + NL);
  for var Platform_: string in PLATFORMS do
  begin
    var Map: string:= TPath.Combine(FWork, 'P.map');
    if TFile.Exists(Map) then TFile.Delete(Map);
    Build(Platform_, Format('cd /d "%s"'#13#10'dcc%s -B -Q -GD -NSSystem;Winapi P.dpr', [FWork, Platform_]), Map, SMALL_MS);
    Compare(TPath.Combine(FWork, 'P.dpr'), Map, Platform_, []);
  end;
end;

procedure TDLTV314startendMapTest.RuntimeTable(const pPlatform: string);
const
  SLOT = 'slot ';
  FINAL = 'final ';
var
  Slots, Finals, Active: TArray<string>;
begin
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\run-order-table')) do
    TFile.Copy(FileName, TPath.Combine(FWork, ExtractFileName(FileName)), True);
  Build(pPlatform, Format('cd /d "%s"'#13#10'dcc%s -B -Q -GD -NSSystem;Winapi TableProbe.dpr', [FWork, pPlatform]), TPath.Combine(FWork, 'TableProbe.map'), SMALL_MS);
  var Said: string:= TDLProcess.Run(TPath.Combine(FWork, 'TableProbe.exe'), [], FWork).StdOut;
  for var Line: string in Said.Replace(#13, '').Split([#10], TStringSplitOptions.ExcludeEmpty) do
  begin
    if Line.StartsWith(SLOT) then Slots:= Slots + [Line.Substring(Length(SLOT))];
    if Line.StartsWith(FINAL) then Finals:= Finals + [Line.Substring(Length(FINAL))];
  end;
  Assert.IsTrue(Length(Slots) > 10, Said);
  Assert.AreEqual('SysInit System', string.Join(' ', Copy(Slots, 0, 2)), 'the first two entries of the table');
  Assert.AreEqual('RtMark System SysInit', string.Join(' ', Finals), 'finalized last');
  var Listed: TArray<string>:= UnitsOfReport(TPath.Combine(FWork, 'TableProbe.dpr'), 'start', pPlatform, Active, []);
  Assert.AreEqual(string.Join(' ', Without(Slots, ['TableProbe'])), string.Join(' ', Without(Listed, Without(Listed, Slots))), 'the whole table');
end;

procedure TDLTV314startendMapTest.DragLint(const pPlatform: string);
begin
  var Project: string:= TDLPaths.Repo('src\cli\drag-lint.dproj');
  var Map: string:= Build(pPlatform, Format('msbuild "%s" /t:Build /p:Config=Release /p:Platform=Win%s /p:DL_ENGINE_EL=0 /p:DCC_MapFile=3 "/p:DCC_ExeOutput=%s" "/p:DCC_DcuOutput=%s" /v:quiet /nologo',
    [Project, pPlatform, FWork, FWork]), TPath.Combine(FWork, 'drag-lint.map'), BIG_MS);
  Compare(Project, Map, pPlatform, ['--config', 'Release']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314startendMapTest);

end.
