unit DLT.V250workspaceidx25.Index;

/// <summary>2.5 row WORKSPACEIDX25: `workspace index` indexes EVERY entry of the workspace config. Each project entry goes
/// into its OWN project index (the database resolve-dbs names, by default &lt;project folder&gt;\_D-RAG\&lt;name&gt;.sqlite)
/// and every scan_dir entry into the workspace's shared folder index. Before the fix every entry went into the one shared
/// database: the second project was refused as "ANOTHER project's database" and a scan_dir entry as "a FOLDER into a
/// PROJECT database".</summary>
/// <remarks>Category v250workspaceidx25. Scratch workspace: P1.dproj (2 units), P2.dproj (1 unit) in another folder and a
/// scan_dir folder Lib (1 unit); hermetic engine (no manifest). Positive controls: a project indexed into a database another
/// project already owns is still refused, and so is a folder indexed into a project database.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The workspace index checks.</summary>
  [TestFixture]
  [Category('v250workspaceidx25')]
  TDLV250workspaceidx25Index = class
  strict private
    FIndexOut: string;
    FIndexExit: Integer;
    FStatus: string;
    FP1DbExists: Boolean;
    FP2DbExists: Boolean;
    FSharedDbExists: Boolean;
    FForeignOut: string;
    FForeignExit: Integer;
    FFolderOut: string;
    FFolderExit: Integer;
  public
    /// <summary>Runs workspace index, workspace status and the two refusal controls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>RED on the base (1/3, exit 1): all three entries index and the verb exits 0.</summary>
    [Test] procedure EveryEntryIndexes;
    /// <summary>RED on the base (refused): the second project gets its own _D-RAG index, and so does the first.</summary>
    [Test] procedure EachProjectHasItsOwnIndex;
    /// <summary>RED on the base (refused): the scan_dir entry is admitted into the shared folder index.</summary>
    [Test] procedure ScanDirEntryIsAdmitted;
    /// <summary>RED on the base (P2 0 files): status counts each project from its own index and the folder from the shared one.</summary>
    [Test] procedure StatusCountsEachEntry;
    /// <summary>Positive control: a project indexed into another project's database is still refused (exit 2).</summary>
    [Test] procedure ForeignProjectDatabaseStillRefused;
    /// <summary>Positive control: a folder indexed into a project database is still refused (exit 2).</summary>
    [Test] procedure FolderIntoProjectDatabaseStillRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  REFUSED = 2;
  UNIT_TEXT = 'interface'#13#10'implementation'#13#10'end.'#13#10;

procedure TDLV250workspaceidx25Index.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v250wsidx');
  try
    Fx.Put('ws\.drag-lint-workspace.json',
      '{"name":"w","shared_db":"shared.sqlite","projects":[{"path":"P1\\P1.dproj"},{"path":"P2\\P2.dproj"},{"path":"Lib","scan_dir":true}]}');
    Fx.Put('ws\P1\P1.dproj', '<Project><ItemGroup><DCCReference Include="U1.pas"/><DCCReference Include="U2.pas"/></ItemGroup></Project>');
    Fx.Put('ws\P1\U1.pas', 'unit U1;'#13#10 + UNIT_TEXT);
    Fx.Put('ws\P1\U2.pas', 'unit U2;'#13#10 + UNIT_TEXT);
    Fx.Put('ws\P2\P2.dproj', '<Project><ItemGroup><DCCReference Include="U3.pas"/></ItemGroup></Project>');
    Fx.Put('ws\P2\U3.pas', 'unit U3;'#13#10 + UNIT_TEXT);
    Fx.Put('ws\Lib\L1.pas', 'unit L1;'#13#10 + UNIT_TEXT);
    var Cfg: string:= Fx.P('ws\.drag-lint-workspace.json');
    var R: TDLProcResult:= TT3.Go(Fx, ['workspace', 'index', '--config', Cfg], {pHermetic=}True);
    FIndexOut:= R.Both;
    FIndexExit:= R.ExitCode;
    FStatus:= TT3.Go(Fx, ['workspace', 'status', '--config', Cfg], {pHermetic=}True).Both;
    FP1DbExists:= TFile.Exists(Fx.P('ws\P1\_D-RAG\P1.sqlite'));
    FP2DbExists:= TFile.Exists(Fx.P('ws\P2\_D-RAG\P2.sqlite'));
    FSharedDbExists:= TFile.Exists(Fx.P('ws\shared.sqlite'));
    { controls: an index P1 owns, then P2 and the Lib folder pointed at it }
    TT3.Go(Fx, ['index', '--project', Fx.P('ws\P1\P1.dproj'), '--db', Fx.P('own-p1.sqlite')], {pHermetic=}True);
    var Foreign: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Fx.P('ws\P2\P2.dproj'), '--db', Fx.P('own-p1.sqlite')], {pHermetic=}True);
    FForeignOut:= Foreign.Both;
    FForeignExit:= Foreign.ExitCode;
    var Folder: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('ws\Lib'), '--db', Fx.P('own-p1.sqlite')], {pHermetic=}True);
    FFolderOut:= Folder.Both;
    FFolderExit:= Folder.ExitCode;
  finally
    Fx.Free;
  end;
end;

procedure TDLV250workspaceidx25Index.EveryEntryIndexes;
begin
  Assert.IsTrue(TRegEx.IsMatch(FIndexOut, 'Done: 3/3 '), 'workspace index summary: ' + FIndexOut);
  Assert.AreEqual(0, FIndexExit, 'workspace index exit code');
end;

procedure TDLV250workspaceidx25Index.EachProjectHasItsOwnIndex;
begin
  Assert.IsTrue(FP1DbExists, 'P1\_D-RAG\P1.sqlite exists: ' + FIndexOut);
  Assert.IsTrue(FP2DbExists, 'P2\_D-RAG\P2.sqlite exists: ' + FIndexOut);
  Assert.IsFalse(TRegEx.IsMatch(FIndexOut, 'ANOTHER project'), 'no project refused: ' + FIndexOut);
end;

procedure TDLV250workspaceidx25Index.ScanDirEntryIsAdmitted;
begin
  Assert.IsTrue(FSharedDbExists, 'shared.sqlite exists');
  Assert.IsFalse(TRegEx.IsMatch(FIndexOut, 'FOLDER into a PROJECT'), 'scan_dir entry not refused: ' + FIndexOut);
end;

procedure TDLV250workspaceidx25Index.StatusCountsEachEntry;
begin
  Assert.IsTrue(TRegEx.IsMatch(FStatus, 'P1\\P1\.dproj\s+2 file\(s\)'), 'P1 (2 units): ' + FStatus);
  Assert.IsTrue(TRegEx.IsMatch(FStatus, 'P2\\P2\.dproj\s+1 file\(s\)'), 'P2 (1 unit): ' + FStatus);
  Assert.IsTrue(TRegEx.IsMatch(FStatus, 'Lib\s+1 file\(s\)'), 'Lib (1 unit): ' + FStatus);
end;

procedure TDLV250workspaceidx25Index.ForeignProjectDatabaseStillRefused;
begin
  Assert.AreEqual(REFUSED, FForeignExit, 'exit code: ' + FForeignOut);
  Assert.IsTrue(TRegEx.IsMatch(FForeignOut, 'ANOTHER project''s database'), FForeignOut);
end;

procedure TDLV250workspaceidx25Index.FolderIntoProjectDatabaseStillRefused;
begin
  Assert.AreEqual(REFUSED, FFolderExit, 'exit code: ' + FFolderOut);
  Assert.IsTrue(TRegEx.IsMatch(FFolderOut, 'FOLDER into a PROJECT'), FFolderOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250workspaceidx25Index);

end.
