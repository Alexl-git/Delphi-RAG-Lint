unit DLT.T4bs2.ManifestParity;

/// <summary>Twin of run_manifest_parity.ps1 (DTEST4B slice 2, 1.68): the win32 and win64 index manifests (third_party\dll-win32 / dll-win64 drag-lint.json of this tree) are present, parse as JSON, expose indexes.sections as an array and are byte-identical.</summary>
/// <remarks>No engine call: the twin reads the two repo files directly. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_manifest_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2ManifestParityTest = class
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
    procedure T1ManifestParityCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.JSON,
  System.Hash,
  DLT.T4bs2.Common;

const
  Rel: array[0..1] of string = ('third_party\dll-win32\drag-lint.json', 'third_party\dll-win64\drag-lint.json');
  Nm: array[0..1] of string = ('win32', 'win64');

procedure TDLT4bs2ManifestParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var P: array[0..1] of string;
  var AllHere: Boolean:= True;
  for var K: Integer:= 0 to 1 do
  begin
    P[K]:= TDLPaths.Repo(Rel[K]);
    var Ok: Boolean:= TFile.Exists(P[K]);
    FRec.Add(Nm[K] + ' manifest present', Ok, Rel[K]);
    if not Ok then
      AllHere:= False;
  end;
  if not AllHere then
    Exit;
  for var K: Integer:= 0 to 1 do
  begin
    var V: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(P[K], TEncoding.UTF8));
    try
      FRec.Add(Nm[K] + ' manifest parses as valid JSON', V <> nil);
      FRec.Add(Nm[K] + ' manifest exposes indexes.sections as an array', (V <> nil) and (V.FindValue('indexes.sections') is TJSONArray));
    finally
      V.Free;
    end;
  end;
  var H32: string:= THashSHA2.GetHashStringFromFile(P[0]);
  var H64: string:= THashSHA2.GetHashStringFromFile(P[1]);
  FRec.Add('win32 and win64 manifests are byte-identical (SHA256)', SameText(H32, H64), 'win32=' + H32 + ' win64=' + H64);
end;

procedure TDLT4bs2ManifestParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2ManifestParityTest.T1ManifestParityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ManifestParityCheck', [
    'win32 manifest present', 'win64 manifest present', 'win32 manifest parses as valid JSON', 'win32 manifest exposes indexes.sections as an array',
    'win64 manifest parses as valid JSON', 'win64 manifest exposes indexes.sections as an array', 'win32 and win64 manifests are byte-identical (SHA256)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2ManifestParityTest);

end.
