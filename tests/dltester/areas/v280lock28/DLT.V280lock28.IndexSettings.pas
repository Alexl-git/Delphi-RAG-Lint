unit DLT.V280lock28.IndexSettings;

/// <summary>2.8 LOCK28: the plugin tells index settings (drag-lint.json) and a workspace file that could not be read apart from
/// ones that are not there or do not name the project.</summary>
/// <remarks>Category v280lock28. The routines that need the IDE are checked in the source text.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>ReadManifestFile, WorkspaceIndexCmdLine and their callers.</summary>
  [TestFixture]
  [Category('v280lock28')]
  TDLV280IndexSettingsTest = class
  public
    /// <summary>A file that is there is read; one that is not there gives no reason.</summary>
    [Test] procedure Manifest_ReadAndMissing;
    /// <summary>A held manifest gives path and program, a damaged one the line.</summary>
    [Test] procedure Manifest_HeldAndDamaged;
    /// <summary>A workspace file gives the workspace command; without one there is no command and no reason.</summary>
    [Test] procedure Workspace_ReadAndMissing;
    /// <summary>A held workspace file gives no command and a reason with path and program.</summary>
    [Test] procedure Workspace_Held;
    /// <summary>A project that opens is not indexed into another database, a rebuild offers no registration, and the save path
    /// says the real reason, when the manifest could not be read.</summary>
    [Test] procedure CallersStop;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Temp,
  DRagLint.Index.Manifest,
  DRagLint.Workspace.Config,
  DragLint.Plugin.IndexJob;

const
  MANIFEST  = '{"indexes":{"sections":[{"name":"App","db":"App.sqlite","roots":["C:\\p\\App.dproj"]}]}}';
  WORKSPACE = '{"name":"All","projects":[]}';
  PLUGIN    = 'src\delphi-plugin\DragLint.Plugin.';

function OwnProcess: string;
begin
  Result:= '(process ' + GetCurrentProcessId.ToString + ')';
end;

{ Runs pProc while this process holds pFile. }
procedure WhileHeld(const pFile: string; const pProc: TProc);
begin
  var LHold: TFileStream:= TFileStream.Create(pFile, fmOpenReadWrite or fmShareExclusive);
  try
    pProc();
  finally
    LHold.Free;
  end;
end;

procedure TDLV280IndexSettingsTest.Manifest_ReadAndMissing;
begin
  var LFile: string:= TPath.Combine(TDLTemp.NewTestDir('V280lock28', 'Manifest'), 'drag-lint.json');
  var LManifest: TIndexManifest;
  var LUnread: string;
  Assert.IsFalse(ReadManifestFile(LFile, '', LManifest, LUnread), 'not there');
  Assert.AreEqual('', LUnread, 'not there is no reason');
  TFile.WriteAllText(LFile, MANIFEST, TEncoding.ASCII);
  Assert.IsTrue(ReadManifestFile(LFile, '', LManifest, LUnread), LUnread);
  Assert.AreEqual(1, Integer(Length(LManifest.Sections)));
end;

procedure TDLV280IndexSettingsTest.Manifest_HeldAndDamaged;
begin
  var LFile: string:= TPath.Combine(TDLTemp.NewTestDir('V280lock28', 'ManifestHeld'), 'drag-lint.json');
  TFile.WriteAllText(LFile, MANIFEST, TEncoding.ASCII);
  WhileHeld(LFile,
    procedure
    begin
      var LManifest: TIndexManifest;
      var LUnread: string;
      Assert.IsFalse(ReadManifestFile(LFile, '', LManifest, LUnread));
      Assert.Contains(LUnread, LFile);
      Assert.Contains(LUnread, OwnProcess);
    end);
  TFile.WriteAllText(LFile, '{"indexes":'#10'  ,}', TEncoding.ASCII);
  var LManifest: TIndexManifest;
  var LUnread: string;
  Assert.IsFalse(ReadManifestFile(LFile, '', LManifest, LUnread));
  Assert.Contains(LUnread, 'line 2');
end;

procedure TDLV280IndexSettingsTest.Workspace_ReadAndMissing;
begin
  var LDir: string:= TDLTemp.NewTestDir('V280lock28', 'Workspace');
  var LUnread: string;
  Assert.AreEqual('', WorkspaceIndexCmdLine('dl.exe', TPath.Combine(LDir, 'App.dproj'), LUnread));
  Assert.AreEqual('', LUnread);
  var LFile: string:= TPath.Combine(LDir, WORKSPACE_FILENAME);
  TFile.WriteAllText(LFile, WORKSPACE, TEncoding.ASCII);
  Assert.AreEqual('"dl.exe" workspace index --config "' + LFile + '"', WorkspaceIndexCmdLine('dl.exe', TPath.Combine(LDir, 'App.dproj'), LUnread));
  Assert.AreEqual('', LUnread);
end;

procedure TDLV280IndexSettingsTest.Workspace_Held;
begin
  var LDir: string:= TDLTemp.NewTestDir('V280lock28', 'WorkspaceHeld');
  var LFile: string:= TPath.Combine(LDir, WORKSPACE_FILENAME);
  TFile.WriteAllText(LFile, WORKSPACE, TEncoding.ASCII);
  WhileHeld(LFile,
    procedure
    begin
      var LUnread: string;
      Assert.AreEqual('', WorkspaceIndexCmdLine('dl.exe', TPath.Combine(LDir, 'App.dproj'), LUnread));
      Assert.Contains(LUnread, LFile);
      Assert.Contains(LUnread, OwnProcess);
    end);
end;

procedure TDLV280IndexSettingsTest.CallersStop;

  procedure Has(const pUnit, pPattern, pWhat: string);
  begin
    Assert.IsTrue(TRegEx.IsMatch(TFile.ReadAllText(TDLPaths.Repo(PLUGIN + pUnit + '.pas'), TEncoding.ASCII), pPattern, [roSingleLine]), pWhat);
  end;

begin
  Has('ProjectNotifier', 'ManifestDbForFile\(FileName, Unread\);.{0,250}?if \(DbPath = ''''\) and \(Unread = ''''\) then DbPath:= ResolveDbPath.{0,200}?ExePath:= if DbPath = '''' then '''' else', 'project open: stops before the template database');
  Has('ProjectNotifier', 'WorkspaceIndexCmdLine\(AExePath, AProjFile, Unread\).{0,250}?GUnreadFileHook\(', 'project open: tells about the workspace file');
  Has('Editor', 'ManifestDbForProject\(Proj, Db, Claimants, Unread\);\s*if Unread <> '''' then\s*begin.{0,250}?Exit;.{0,2500}?RegisterProjectQuestion', 'rebuild: stops before the offer to register');
  Has('DbResolver', 'if Unread <> '''' then AWhy:= Unread;', 'save: the real reason');
  Has('DbResolver', 'procedure TellUnread.{0,250}?GUnreadFileHook\(', 'the Messages window is told');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280IndexSettingsTest);

end.