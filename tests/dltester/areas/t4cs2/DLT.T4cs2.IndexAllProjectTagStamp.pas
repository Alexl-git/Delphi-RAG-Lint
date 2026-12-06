unit DLT.T4cs2.IndexAllProjectTagStamp;

/// <summary>Twin of run_index_all_project_tag_stamp.ps1 (D27): the `project_tag` stamp written by the MANIFEST path (`index --all --only &lt;section&gt;`) and its clearing. T1 a one-root closure section stamps the project file's base name (not the section name, not the DB name); T2 the same DB after its section grows a second root: the stamp is cleared; T3 a one-root section again: the stamp comes back; P1 control: a folder (library) section over a stamped DB clears it too.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner's Check names without the "(got ...)" tail). Every engine call is a SPAWNED engine run in the scratch folder, where the twin writes its own .drag-lint.json (outDir ".", one section); the manifest never names a real DB. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_all_project_tag_stamp.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexAllProjectTagStampTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1TagStampCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4cs2.Common;

const
  ID_V_ONE = 'V the one-root section indexed (exit 0)';
  ID_V_DB = 'V the database the manifest names exists';
  ID_T1 = 'T1 a one-root closure section stamps the project file''s name';
  ID_V_TWO = 'V the two-root section indexed (exit 0)';
  ID_T2 = 'T2 after the section grows a second root, the old project''s stamp is gone';
  ID_T3 = 'T3 a one-root section stamps again after being cleared';
  ID_V_FOLDER = 'V the folder section indexed (exit 0)';
  ID_P1 = 'P1 a folder (library) section over a stamped DB clears the stamp';
  SECTION = 'TagProbeSection';

/// <summary>The runner's Manifest: a .drag-lint.json with one section over the given include paths.</summary>
procedure WriteManifest(pFx: TC4Fx; const pInclude: array of string);
begin
  var Items: string:= '';
  for var P: string in pInclude do
    Items:= Items + (if Items = '' then '' else ', ') + '"' + P.Replace('\', '\\') + '"';
  pFx.Put('.drag-lint.json', '{ "indexes": { "outDir": ".", "sections": [ { "name": "' + SECTION + '", "db": "TagProbeDb.sqlite", "include": [' + Items + '] } ] } }');
end;

/// <summary>The runner's IndexAll: `index --all --only &lt;section&gt; [mode]` from the scratch folder.</summary>
function IndexAll(pFx: TC4Fx; const pMode: string): TDLProcResult;
begin
  var A: TArray<string>:= ['index', '--all', '--only', SECTION];
  if pMode <> '' then
    A:= A + [pMode];
  Result:= TT3.Go(pFx, A);
end;

procedure TDLT4cs2IndexAllProjectTagStampTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2tagstamp');
  try
    T4WriteTagFixture(Fx);
    var Db: string:= Fx.P('TagProbeDb.sqlite');
    WriteManifest(Fx, ['.\app\AlphaApp.dpr']);
    var R: TDLProcResult:= IndexAll(Fx, '');
    FRec.Add(ID_V_ONE, R.ExitCode = 0, R.Both);
    FRec.Add(ID_V_DB, TFile.Exists(Db), Db);
    var T1: string:= T4TagOf(Fx, Db);
    FRec.Add(ID_T1, T1 = 'AlphaApp', 'got ''' + T1 + '''');
    WriteManifest(Fx, ['.\app\AlphaApp.dpr', '.\app\BetaApp.dpr']);
    R:= IndexAll(Fx, '--rebuild');
    FRec.Add(ID_V_TWO, R.ExitCode = 0, R.Both);
    var T2: string:= T4TagOf(Fx, Db);
    FRec.Add(ID_T2, T2 = '', 'got ''' + T2 + '''');
    WriteManifest(Fx, ['.\app\BetaApp.dpr']);
    R:= IndexAll(Fx, '--rebuild');
    var T3: string:= T4TagOf(Fx, Db);
    FRec.Add(ID_T3, T3 = 'BetaApp', 'got ''' + T3 + ''' ' + R.Both);
    WriteManifest(Fx, ['.\lib']);
    R:= IndexAll(Fx, '--rebuild');
    FRec.Add(ID_V_FOLDER, R.ExitCode = 0, R.Both);
    var T4: string:= T4TagOf(Fx, Db);
    FRec.Add(ID_P1, T4 = '', 'got ''' + T4 + '''');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexAllProjectTagStampTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexAllProjectTagStampTest.T1TagStampCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TagStampCheck', [ID_V_ONE, ID_V_DB, ID_T1, ID_V_TWO, ID_T2, ID_T3, ID_V_FOLDER, ID_P1]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexAllProjectTagStampTest);

end.
