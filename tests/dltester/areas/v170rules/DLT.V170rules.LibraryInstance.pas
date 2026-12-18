unit DLT.V170rules.LibraryInstance;

/// <summary>Tests of TAINT-JSON-FLOOD (1.70): the field of a LIBRARY class (System.JSON TJSONString.FValue) is shared by every user of the class, so a value stored into one instance is not the value an unrelated routine reads from another.</summary>
/// <remarks>Fixture tests\lint-project\taint-libinst. LibText.pas is copied below an Embarcadero folder (library source), the two units beside it. Without the fix the password of uSecret.StoreSecret reaches every sink. Positive controls: the same shape inside one routine, through an argument, through two callees of one caller and through two methods of one class is still reported. The last test copies LibText.pas as a project unit: a project class keeps the object-insensitive walk. Category v170rules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Taint through a library class field: kept between related routines, dropped between unrelated ones.</summary>
  [TestFixture]
  [Category('v170rules')]
  TDLV170LibraryInstanceTest = class
  strict private
    FDir: string;
    FLibJson: string;
    FOwnJson: string;
    FErr: string;
    function LintCopy(const pName, pLibFolder: string): string;
    procedure AssertSink(const pJson, pMarker: string; pExpected: Boolean);
  public
    /// <summary>Indexes and lints two scratch copies: LibText as library source and as project source.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The false chain: no finding at a sink whose TLibText was built from a constant.</summary>
    [Test] procedure UnrelatedReaderIsSilent;
    /// <summary>Positive control: write and read in one routine.</summary>
    [Test] procedure SameRoutineIsReported;
    /// <summary>Positive control: the object is passed to the routine that reads it.</summary>
    [Test] procedure PassedObjectIsReported;
    /// <summary>Positive control: one callee builds the object, another callee of the same caller reads it.</summary>
    [Test] procedure SiblingCalleesAreReported;
    /// <summary>Positive control: two methods of one class share the object through a field.</summary>
    [Test] procedure MethodsOfOneClassAreReported;
    /// <summary>A project class is not affected: the unrelated reader is still reported there.</summary>
    [Test] procedure ProjectClassKeepsTheWideWalk;
    /// <summary>CYCLEBASE (1.70): a library object held in a unit variable is one object for every routine; an
    /// unrelated writer and reader of that variable are reported.</summary>
    [Test] procedure GlobalHolderIsReported;
    /// <summary>CYCLEBASE (1.70): a library object held in a field of a project class, read through another
    /// project object's field, is reported.</summary>
    [Test] procedure ProjectFieldHolderIsReported;
    /// <summary>CYCLEBASE (1.70) negative control: a held object that no writer of the source touches stays silent.</summary>
    [Test] procedure UntouchedGlobalIsSilent;
    /// <summary>CYCLEBASE (1.70) negative control: two unrelated classes with a same-named field; the writer fills one,
    /// the reader reads the other -- holders are bound by identity, not by name, so there is no finding.</summary>
    [Test] procedure SameNamedFieldOfAnotherClassIsSilent;
  end;

implementation

uses
  DLT.WorkDir,
  DLT.Paths,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine;

const
  RULE = 'taint-path-traversal';
  FIXTURE = 'tests\lint-project\taint-libinst\';
  READERS = 'uReaders.pas';

function TDLV170LibraryInstanceTest.LintCopy(const pName, pLibFolder: string): string;
begin
  var LRoot: string:= TPath.Combine(FDir, pName);
  var LLib: string:= TPath.Combine(LRoot, pLibFolder);
  TDirectory.CreateDirectory(LLib);
  TFile.Copy(TDLPaths.Repo(FIXTURE + 'LibText.pas'), TPath.Combine(LLib, 'LibText.pas'));
  for var LUnit: string in ['uSecret.pas', READERS] do
    TFile.Copy(TDLPaths.Repo(FIXTURE + LUnit), TPath.Combine(LRoot, LUnit));
  var LCfg: string:= TPath.Combine(FDir, 'empty.json');
  TFile.WriteAllText(LCfg, '{}', TEncoding.ASCII);
  var LDb: string:= TPath.Combine(FDir, pName + '.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', LRoot, '--db', LDb], FDir);
  FErr:= FErr + R.StdErr;
  R:= TDLEngine.Run(['lint-all', '--db', LDb, '--library-db', 'none', '--rule', RULE, '--json', '--quiet', '--config', LCfg], FDir);
  FErr:= FErr + R.StdErr;
  Result:= R.StdOut;
end;

procedure TDLV170LibraryInstanceTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v170libinst');
  FLibJson:= LintCopy('lib', 'Embarcadero\source');
  FOwnJson:= LintCopy('own', 'common');
end;

procedure TDLV170LibraryInstanceTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV170LibraryInstanceTest.AssertSink(const pJson, pMarker: string; pExpected: Boolean);
begin
  var LLine: Integer:= 0;
  var LText: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + READERS));
  for var I: Integer:= 0 to High(LText) do
    if LText[I].Contains('{ ' + pMarker + ' }') then LLine:= I + 1;
  Assert.IsTrue(LLine > 0, 'marker ' + pMarker + ' is not in the fixture');
  var LFound: Boolean:= False;
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(LRoot is TJSONArray, 'lint-all gave no JSON array; stderr: ' + FErr);
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if (LItem.GetValue<string>('rule', '') = RULE) and (LItem.GetValue<Integer>('start_line', 0) = LLine)
         and LItem.GetValue<string>('file_path', '').EndsWith(READERS, True) then LFound:= True;
  finally
    LRoot.Free;
  end;
  Assert.AreEqual(pExpected, LFound, Format('%s at the %s sink, line %d; answer: %s', [RULE, pMarker, LLine, pJson]));
end;

procedure TDLV170LibraryInstanceTest.UnrelatedReaderIsSilent;
begin
  AssertSink(FLibJson, 'UNRELATED', False);
end;

procedure TDLV170LibraryInstanceTest.SameRoutineIsReported;
begin
  AssertSink(FLibJson, 'SAME', True);
end;

procedure TDLV170LibraryInstanceTest.PassedObjectIsReported;
begin
  AssertSink(FLibJson, 'PASSED', True);
end;

procedure TDLV170LibraryInstanceTest.SiblingCalleesAreReported;
begin
  AssertSink(FLibJson, 'SIBLING', True);
end;

procedure TDLV170LibraryInstanceTest.MethodsOfOneClassAreReported;
begin
  AssertSink(FLibJson, 'HOLDER', True);
end;

procedure TDLV170LibraryInstanceTest.ProjectClassKeepsTheWideWalk;
begin
  AssertSink(FOwnJson, 'UNRELATED', True);
end;

procedure TDLV170LibraryInstanceTest.GlobalHolderIsReported;
begin
  AssertSink(FLibJson, 'GLOBAL', True);
end;

procedure TDLV170LibraryInstanceTest.ProjectFieldHolderIsReported;
begin
  AssertSink(FLibJson, 'FIELDCHAIN', True);
end;

procedure TDLV170LibraryInstanceTest.UntouchedGlobalIsSilent;
begin
  AssertSink(FLibJson, 'OTHERGLOBAL', False);
end;

procedure TDLV170LibraryInstanceTest.SameNamedFieldOfAnotherClassIsSilent;
begin
  AssertSink(FLibJson, 'SAMENAME', False);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170LibraryInstanceTest);

end.
