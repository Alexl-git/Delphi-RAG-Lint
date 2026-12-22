unit DLT.V220lsps6.TypedMixing;

/// <summary>2.2 slice S6: proof that the DelphiLSP fallback of interface-object-mixing (LSPS5 R13) fires, on tests\fixtures\v220\lsps6 with a small
/// library DB (stand-in TComponent) and a typefacts sidecar written by the test.</summary>
/// <remarks>The alias source of the fixture is a TWidget the index cannot type. With a fresh fact answering a TComponent descendant AND the library
/// that places that type, the finding at the manual Free is dropped; without the sidecar, without the library, or with a fact for a plain class it
/// stays. The three controls make the drop attributable to the fallback alone. Category v220lsps6.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>interface-object-mixing at an alias source typed only by DelphiLSP.</summary>
  [TestFixture]
  [Category('v220lsps6')]
  TDLV220TypedMixingTest = class
  strict private
    FDir   : string;
    FLib   : string;
    FDb    : string;
    FPlain : string;
    function MixLines(const pDb, pLibArg: string): string;
    function Lines(pWithFact: Boolean): string;
  public
    /// <summary>Copies the fixture, indexes library and project, writes the sidecar for the project index and none for a twin index.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Fact (TComponent descendant) + library: the FACT routine is silent, the NOFACT and PLAINFACT routines report.</summary>
    [Test] procedure FactAndLibraryDropOnlyTheComponentSite;
    /// <summary>Positive control: no sidecar -> every routine reports (the finding exists without the fact).</summary>
    [Test] procedure NoSidecarAllReport;
    /// <summary>Positive control: sidecar but no library -> the type cannot be placed, every routine reports.</summary>
    [Test] procedure NoLibraryAllReport;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore,
  DRagLint.V220.TypedRules2,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Process,
  DLT.Engine;

const
  FIXTURES = 'tests\fixtures\v220\lsps6';
  RULE = 'interface-object-mixing';
  UNIT_NAME = 'Mix.pas';

{ The fact DelphiLSP would answer for the alias source of a line: TLibControl for a FACT line, TLibPlain for a PLAINFACT line, none for NOFACT. }
procedure WriteFacts(const pDb, pUnit: string);
begin
  var LLines: TArray<string>:= TFile.ReadAllLines(pUnit);
  var LStore: TTypeFactsStore:= TTypeFactsStore.Create(TypeFactsPathFor(pDb));
  try
    for var LSite: TTypedSite2 in CollectTypedSites2(pUnit) do
    begin
      var LText: string:= LLines[LSite.Line - 1].TrimRight;
      var LType: string:= '';
      if LText.EndsWith(' FACT') then LType:= 'TLibControl'
      else if LText.EndsWith('PLAINFACT') then LType:= 'TLibPlain';
      if LType = '' then Continue;
      var LFact: TTypeFact:= Default(TTypeFact);
      LFact.FilePath:= pUnit;
      LFact.FileHash:= FileContentHash(pUnit);
      LFact.Line:= LSite.Line;
      LFact.Col:= LSite.Col;
      LFact.Name:= LSite.Name;
      LFact.Outcome:= tfoAnswered;
      LFact.DeclKind:= 'variable';
      LFact.MemberName:= LSite.Name;
      LFact.LspTypeText:= LType;
      LFact.Signature:= 'var ' + LSite.Name + ': ' + LType;
      LStore.Put(LFact);
    end;
  finally
    LStore.Free;
  end;
end;

procedure TDLV220TypedMixingTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220lsps6');
  var LSrc: string:= TPath.Combine(FDir, 'proj');
  TDirectory.CreateDirectory(LSrc);
  for var LName: string in ['Mix.pas', 'P.dpr'] do
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), 'proj\' + LName), TPath.Combine(LSrc, LName));
  var LLibSrc: string:= TPath.Combine(FDir, 'lib');
  TDirectory.CreateDirectory(LLibSrc);
  TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), 'lib\uLibComp.pas'), TPath.Combine(LLibSrc, 'uLibComp.pas'));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  FLib:= TPath.Combine(FDir, 'lib.sqlite');
  FDb:= TPath.Combine(FDir, 'p.sqlite');
  FPlain:= TPath.Combine(FDir, 'q.sqlite');
  Assert.AreEqual(0, TDLEngine.Run(['index', LLibSrc, '--db', FLib], FDir).ExitCode, 'library index');
  Assert.AreEqual(0, TDLEngine.Run(['index', LSrc, '--db', FDb, '--library-db', FLib], FDir).ExitCode, 'project index');
  Assert.AreEqual(0, TDLEngine.Run(['index', LSrc, '--db', FPlain, '--library-db', FLib], FDir).ExitCode, 'twin index');
  WriteFacts(FDb, TPath.Combine(LSrc, UNIT_NAME));
  Assert.IsTrue(TFile.Exists(TypeFactsPathFor(FDb)), 'sidecar written');
  Assert.IsFalse(TFile.Exists(TypeFactsPathFor(FPlain)), 'the twin has no sidecar');
end;

procedure TDLV220TypedMixingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The sorted start lines of the rule's findings on Mix.pas. }
function TDLV220TypedMixingTest.MixLines(const pDb, pLibArg: string): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', pDb, '--library-db', pLibArg, '--enable', RULE, '--json', '--quiet', '--config',
    TPath.Combine(FDir, 'empty.json')], FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  var LList: TList<Integer>:= TList<Integer>.Create;
  try
    Assert.IsNotNull(LRoot, 'no JSON (exit ' + R.ExitCode.ToString + '); stderr: ' + R.StdErr);
    var LItems: TJSONArray:= if LRoot is TJSONArray then TJSONArray(LRoot) else LRoot.GetValue<TJSONArray>('findings');
    for var LItem: TJSONValue in LItems do
      if (LItem.GetValue<string>('rule') = RULE) and LItem.GetValue<string>('file_path').EndsWith(UNIT_NAME) then
        LList.Add(LItem.GetValue<Integer>('start_line'));
    LList.Sort;
    Result:= '';
    for var L: Integer in LList do Result:= Result + (if Result = '' then '' else ',') + L.ToString;
  finally
    LList.Free;
    LRoot.Free;
  end;
end;

{ The 1-based lines of the manual Free calls the fixture marks FIRE and, when pWithFact, also those marked FACT. }
function TDLV220TypedMixingTest.Lines(pWithFact: Boolean): string;
begin
  Result:= '';
  var LAll: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, 'proj\' + UNIT_NAME));
  for var I: Integer:= 0 to High(LAll) do
  begin
    var LText: string:= LAll[I].TrimRight;
    if LText.Contains('C.Free;') and (LText.EndsWith('// FIRE') or (pWithFact and LText.EndsWith('// FACT'))) then
      Result:= Result + (if Result = '' then '' else ',') + (I + 1).ToString;
  end;
end;

procedure TDLV220TypedMixingTest.FactAndLibraryDropOnlyTheComponentSite;
begin
  Assert.AreNotEqual(Lines(True), Lines(False), 'the fixture has a FACT line');
  Assert.AreEqual(Lines(False), MixLines(FDb, FLib), 'only the FIRE lines report; the FACT line is dropped by the typed fallback');
end;

procedure TDLV220TypedMixingTest.NoSidecarAllReport;
begin
  Assert.AreEqual(Lines(True), MixLines(FPlain, FLib), 'without a fact every manual Free reports');
end;

procedure TDLV220TypedMixingTest.NoLibraryAllReport;
begin
  Assert.AreEqual(Lines(True), MixLines(FDb, 'none'), 'without the library TLibControl cannot be placed under TComponent');
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV220TypedMixingTest);

end.
