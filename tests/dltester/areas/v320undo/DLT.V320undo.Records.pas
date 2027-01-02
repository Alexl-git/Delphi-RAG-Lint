unit DLT.V320undo.Records;

/// <summary>2.20: `repo restore --run` and `bookmarks-restore` write nothing when their record is a copy and names files of another folder.</summary>
/// <remarks>The manifest is written by the test, as 2.19.0 and as 2.20 write it; the real runs are in area t4cs6 (M0 - M9) and t2a2. Category v320undo.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>Records with full paths in a copied folder.</summary>
  [TestFixture]
  [Category('v320undo')]
  TDLV320RecordsTest = class
  strict private
    FDir: string;
    function Path(const pFile: string): string;
    procedure Put(const pFile, pText: string);
    procedure Holds(const pFile, pText: string);
    procedure MakeRun(const pCode: string; pOldFile: Boolean);
    function Restore(const pHome: string; pExit: Integer): string;
    function Bookmarks(const pArgs: TArray<string>; pExit: Integer): string;
  public
    /// <summary>An empty work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The run folder beside the repository was copied with it: refused, nothing written or deleted in both folders; in its own place the
    /// run is taken back.</summary>
    /// <param name="pCode">Where the units are: below the repository or beside it.</param>
    /// <param name="pOldFile">True = as 2.19.0 wrote it.</param>
    [Test]
    [TestCase('2.20', 'P\code,False')]
    [TestCase('2.19.0', 'P\code,True')]
    [TestCase('2.20 beside', 'code,False')]
    [TestCase('2.19.0 beside', 'code,True')]
    procedure Run_CopiedFolder(const pCode: string; pOldFile: Boolean);
    /// <summary>bookmarks-restore: the sidecar was copied with the sources: refused, nothing written; in its own place restored.</summary>
    [Test] procedure Bookmarks_CopiedFolder;
    /// <summary>A sidecar that was only put somewhere else still restores.</summary>
    [Test] procedure Bookmarks_SidecarMoved;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.JSON,
  DLT.WorkDir;

const
  BEFORE = 'unit uA; // before'#13#10;
  AFTER = 'unit uA; // after'#13#10;
  RUN_FOLDER = '\P\dl-orm-runs\r1';
  MARKED = 'unit uM;'#13#10'interface'#13#10'implementation'#13#10'// dl:bk3 look here'#13#10'end.'#13#10;

procedure TDLV320RecordsTest.Setup;
begin
  FDir := TDLWorkDir.New('v320undo');
end;

procedure TDLV320RecordsTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV320RecordsTest.Path(const pFile: string): string;
begin
  Result := TPath.Combine(FDir, pFile);
end;

procedure TDLV320RecordsTest.Put(const pFile, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(Path(pFile)));
  TFile.WriteAllText(Path(pFile), pText, TEncoding.ASCII);
end;

procedure TDLV320RecordsTest.Holds(const pFile, pText: string);
begin
  Assert.IsTrue(TFile.Exists(Path(pFile)), pFile + ' is there');
  Assert.AreEqual(pText, TFile.ReadAllText(Path(pFile), TEncoding.ASCII), pFile);
end;

{ A run that changed uA and made uB. }
procedure TDLV320RecordsTest.MakeRun(const pCode: string; pOldFile: Boolean);
var
  VRoot, VItem: TJSONObject;
  VFiles: TJSONArray;
  VName: string;
begin
  Put('A\' + pCode + '\uA.pas', AFTER);
  Put('A\' + pCode + '\uB.pas', AFTER);
  Put('A' + RUN_FOLDER + '\files\1.before', BEFORE);
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('run', 'r1').AddPair('verb', 'gen-orm');
    if not pOldFile then
      VRoot.AddPair('manifest', Path('A' + RUN_FOLDER + '\manifest.json'));
    VFiles := TJSONArray.Create;
    VRoot.AddPair('files', VFiles);
    for VName in ['uA', 'uB'] do
    begin
      VItem := TJSONObject.Create;
      VFiles.AddElement(VItem);
      VItem.AddPair('file', Path('A\' + pCode + '\' + VName + '.pas')).AddPair('existed', TJSONBool.Create(VName = 'uA'));
      VItem.AddPair('before_sha256', if VName = 'uA' then THashSHA2.GetHashString(BEFORE) else '').AddPair('snapshot', if VName = 'uA' then 'files\1.before' else '');
      VItem.AddPair('after_sha256', THashSHA2.GetHashString(AFTER));
    end;
    Put('A' + RUN_FOLDER + '\manifest.json', VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

function TDLV320RecordsTest.Restore(const pHome: string; pExit: Integer): string;
var
  VRun: TDLRunResult;
begin
  VRun := TDLEngine.Run(['repo', 'restore', '--run', Path(pHome + RUN_FOLDER), '--apply'], FDir);
  Result := VRun.Both;
  Assert.AreEqual<Integer>(pExit, VRun.ExitCode, Result);
end;

procedure TDLV320RecordsTest.Run_CopiedFolder(const pCode: string; pOldFile: Boolean);
var
  VHome, VUnit: string;
begin
  MakeRun(pCode, pOldFile);
  TDirectory.Copy(Path('A'), Path('B'));
  Assert.Contains(Restore('B', 2), 'is a copy, or its folder was moved');
  for VHome in ['A\', 'B\'] do
    for VUnit in ['\uA.pas', '\uB.pas'] do
      Holds(VHome + pCode + VUnit, AFTER);
  Assert.Contains(Restore('A', 0), '1 restore, 1 delete');
  Holds('A\' + pCode + '\uA.pas', BEFORE);
  Assert.IsFalse(TFile.Exists(Path('A\' + pCode + '\uB.pas')), 'the run had made it');
  Holds('B\' + pCode + '\uA.pas', AFTER);
end;

function TDLV320RecordsTest.Bookmarks(const pArgs: TArray<string>; pExit: Integer): string;
var
  VRun: TDLRunResult;
begin
  VRun := TDLEngine.Run(pArgs, FDir);
  Result := VRun.Both;
  Assert.AreEqual<Integer>(pExit, VRun.ExitCode, Result);
end;

procedure TDLV320RecordsTest.Bookmarks_CopiedFolder;
var
  VStripped: string;
begin
  Put('A\uM.pas', MARKED);
  Bookmarks(['bookmarks-strip', '--in', Path('A'), '--output', Path('A\side.json'), '--apply'], 0);
  VStripped := TFile.ReadAllText(Path('A\uM.pas'), TEncoding.ASCII);
  Assert.AreNotEqual(MARKED, VStripped, 'control');
  TDirectory.Copy(Path('A'), Path('B'));
  Assert.Contains(Bookmarks(['bookmarks-restore', '--from', Path('B\side.json'), '--apply'], 4), 'the sidecar is a copy');
  Holds('A\uM.pas', VStripped);
  Holds('B\uM.pas', VStripped);
  Bookmarks(['bookmarks-restore', '--from', Path('A\side.json'), '--apply'], 0);
  Holds('A\uM.pas', MARKED);
end;

procedure TDLV320RecordsTest.Bookmarks_SidecarMoved;
begin
  Put('A\uM.pas', MARKED);
  Bookmarks(['bookmarks-strip', '--in', Path('A'), '--output', Path('A\side.json'), '--apply'], 0);
  TDirectory.CreateDirectory(Path('C'));
  TFile.Move(Path('A\side.json'), Path('C\side.json'));
  Bookmarks(['bookmarks-restore', '--from', Path('C\side.json'), '--apply'], 0);
  Holds('A\uM.pas', MARKED);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320RecordsTest);

end.
