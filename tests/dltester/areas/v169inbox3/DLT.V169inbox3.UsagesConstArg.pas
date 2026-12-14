unit DLT.V169inbox3.UsagesConstArg;

/// <summary>1.69 INBOX3 item 2 (docs\INBOX-usages-const-call-arg.md): `usages` lists a constant passed as a call
/// ARGUMENT as a read at every such site.</summary>
/// <remarks>
/// <para>Not reproducible on 1.68.3: the reported DRagLint.CLI.pas sites were already listed as reads; the narrow
/// (default) text output prints counts only ("writes: 0" is right for a constant) and the sites come with
/// --width wide or --json. This pins the behaviour so a later extraction change cannot drop it silently.</para>
/// <para>Fixture tests\fixtures\v169inbox3\constarg (index with --library-db none): uConstArgUse passes SCAN_KEY as
/// an argument at the lines marked {ARG} -- a method call in both arms of an if/else and an argument of a nested
/// call. Category v169inbox3.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>usages of a constant passed as a call argument.</summary>
  [TestFixture]
  [Category('v169inbox3')]
  TDLTV169Inbox3UsagesConstArgTest = class
  strict private
    FWork: string;
    FDb: string;
  public
    /// <summary>Copies the fixture and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The reads of SCAN_KEY in uConstArgUse are exactly its {ARG} lines; no writes.</summary>
    [Test] procedure ArgumentSitesAreReads;
    /// <summary>Control: the fixture marks argument sites and the constant has one declaration.</summary>
    [Test] procedure FixtureAndDeclarationControl;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE_DIR = 'tests\fixtures\v169inbox3\constarg';
  USE_UNIT = 'uConstArgUse.pas';
  ARG_MARK = '{ARG}';
  CONST_NAME = 'SCAN_KEY';

/// <summary>Comma-joined 1-based numbers of the lines of uConstArgUse that carry the {ARG} marker.</summary>
function ArgLines: string;
begin
  Result:= '';
  var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE_DIR + '\' + USE_UNIT));
  for var I: Integer:= 0 to High(Src) do
    if Src[I].Contains(ARG_MARK) then
      Result:= Result + IntToStr(I + 1) + ',';
end;

/// <summary>usages --json of SCAN_KEY; the caller frees the object (nil when the output does not parse).</summary>
function UsagesJson(const pDb, pWork: string): TJSONObject;
begin
  var Out: string:= TDLEngine.Run(['usages', '--name', CONST_NAME, '--db', pDb, '--json'], pWork).StdOut;
  var B: Integer:= Out.IndexOf('{');
  Result:= (if B < 0 then nil else TJSONObject.ParseJSONValue(Out.Substring(B)) as TJSONObject);
end;

procedure TDLTV169Inbox3UsagesConstArgTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169inbox3constarg');
  var Fx: string:= TPath.Combine(FWork, 'constarg');
  TDirectory.CreateDirectory(Fx);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE_DIR), '*.pas') do
    TDLWorkDir.CopyInto(F, Fx);
  FDb:= TPath.Combine(FWork, 'c.sqlite');
  TDLEngine.Run(['index', Fx, '--db', FDb, '--library-db', 'none'], FWork);
end;

procedure TDLTV169Inbox3UsagesConstArgTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV169Inbox3UsagesConstArgTest.ArgumentSitesAreReads;
begin
  var J: TJSONObject:= UsagesJson(FDb, FWork);
  Assert.IsNotNull(J, 'usages --json parsed');
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    for var R: TJSONValue in J.GetValue<TJSONArray>('reads') do
      if (R as TJSONObject).GetValue<string>('file').EndsWith(USE_UNIT, True) then
        Lines.Add((R as TJSONObject).GetValue<Integer>('line'));
    Lines.Sort;
    var Got: string:= '';
    for var L: Integer in Lines do
      Got:= Got + IntToStr(L) + ',';
    Assert.AreEqual(ArgLines, Got, CONST_NAME + ' reads in ' + USE_UNIT);
    Assert.AreEqual(0, J.GetValue<TJSONArray>('writes').Count, CONST_NAME + ' writes');
  finally
    Lines.Free;
    J.Free;
  end;
end;

procedure TDLTV169Inbox3UsagesConstArgTest.FixtureAndDeclarationControl;
begin
  Assert.AreNotEqual('', ArgLines, 'fixture marks {ARG} lines');
  var J: TJSONObject:= UsagesJson(FDb, FWork);
  Assert.IsNotNull(J, 'usages --json parsed');
  try
    Assert.AreEqual(1, J.GetValue<TJSONArray>('declarations').Count, CONST_NAME + ' declarations');
  finally
    J.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169Inbox3UsagesConstArgTest);

end.