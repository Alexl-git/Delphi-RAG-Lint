unit DLT.V169store.FwRec2;

/// <summary>1.69 EXT169-STORE row FWREC-2: the framework fact. project_settings holds the sibling
/// .dproj's FrameworkType for a .dpr / .dpk (ordinal 0), and files.framework holds 'VCL' / 'FMX' / NULL
/// per file: from the paired form file (FWREC-3: .dfm -> VCL, .fmx -> FMX; a form file itself by its
/// extension), else -- in a PROJECT index only -- the project's FrameworkType, else NULL. Never
/// inferred from uses prefixes.</summary>
/// <remarks>Contract: C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt row FWREC-2 (runner
/// run_v169_EXT_FWREC_2.ps1 checks P1/P2 and X1-X4, all in a FOLDER index, where uFwPlain.pas has no
/// signal and stays NULL), plus M1: `index --project FwApp.dproj` gives the formless units the project
/// value. Indexes tests\fixtures\v169\fwrec_2 through TDLEngine.Run (inproc or exe mode). P1 is the
/// positive control (the .dproj reader runs: DCC_Namespace). Category v169store.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces;

type
  /// <summary>The framework fact on the fwrec_2 fixture, folder and project mode.</summary>
  [TestFixture]
  [Category('v169store')]
  TDLV169StoreFwRec2Test = class
  strict private
    FDir    : string;
    FWork   : string;
    FPrjWork: string;
    FStore  : ISymbolStore;
    FPrj    : ISymbolStore;
  public
    /// <summary>Indexes the fixture in folder mode and in project mode, opens both DBs read-only.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the stores and drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: project_settings DCC_Namespace of FwApp.dpr = System;Vcl (the .dproj reader runs).</summary>
    [Test] procedure P1_DccNamespace;
    /// <summary>X1: project_settings (FwApp.dpr, FrameworkType, 0, VCL).</summary>
    [Test] procedure X1_FrameworkTypeSetting;
    /// <summary>X2-X4: folder index -- VCL / FMX from the form files, NULL without a form or a project.</summary>
    [Test] procedure X2_X4_FolderFramework;
    /// <summary>M1: project index -- the formless units and the .dpr take the project's VCL; the FMX
    /// form unit keeps FMX (the pairing wins over the project value).</summary>
    [Test] procedure M1_ProjectFramework;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Storage.SQLite,
  DLT.V169store.FwRec3,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE  = 'tests\fixtures\v169\fwrec_2';
  SQL_FW   = 'SELECT path, COALESCE(framework, ''<null>'') FROM files WHERE path NOT LIKE ''%.dproj'' ORDER BY path';
  SQL_SET  = 'SELECT ps.ordinal, ps.value FROM project_settings ps JOIN files f ON f.id = ps.file_id ' +
    'WHERE f.path LIKE ''%%FwApp.dpr'' AND ps.setting = ''%s'' ORDER BY ps.ordinal';

/// <summary>Indexes one copy of the fixture into its own DB; returns the store, read-only.</summary>
function IndexCopy(const pDir, pName: string; const pProject: Boolean; out pWork: string): ISymbolStore;
var
  Db: string;
  R : TDLRunResult;
begin
  pWork:= TPath.Combine(pDir, pName);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), pWork);
  Db:= TPath.Combine(pDir, pName + '.sqlite');
  R:= if pProject then TDLEngine.Run(['index', '--project', TPath.Combine(pWork, 'FwApp.dproj'), '--db', Db, '--library-db', 'none'], pDir)
    else TDLEngine.Run(['index', pWork, '--db', Db, '--library-db', 'none'], pDir);
  Assert.IsTrue(TFile.Exists(Db), pName + ': index built no DB: ' + R.Both);
  Result:= TSQLiteSymbolStore.Create(Db, True);
end;

procedure TDLV169StoreFwRec2Test.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v169store-fwrec2');
  FStore:= IndexCopy(FDir, 'fx', False, FWork);
  FPrj:= IndexCopy(FDir, 'prj', True, FPrjWork);
end;

procedure TDLV169StoreFwRec2Test.TearDownFixture;
begin
  FStore:= nil;
  FPrj:= nil;
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV169StoreFwRec2Test.P1_DccNamespace;
begin
  Assert.AreEqual('0:System 1:Vcl', V169Rows(FStore, FWork, Format(SQL_SET, ['DCC_Namespace'])));
end;

procedure TDLV169StoreFwRec2Test.X1_FrameworkTypeSetting;
begin
  Assert.AreEqual('0:VCL', V169Rows(FStore, FWork, Format(SQL_SET, ['FrameworkType'])));
end;

procedure TDLV169StoreFwRec2Test.X2_X4_FolderFramework;
begin
  Assert.AreEqual('FwApp.dpr:<null> uFwFmx.fmx:FMX uFwFmx.pas:FMX uFwPlain.pas:<null> uFwVcl.dfm:VCL uFwVcl.pas:VCL',
    V169Rows(FStore, FWork, SQL_FW));
end;

procedure TDLV169StoreFwRec2Test.M1_ProjectFramework;
begin
  Assert.AreEqual('FwApp.dpr:VCL uFwFmx.fmx:FMX uFwFmx.pas:FMX uFwPlain.pas:VCL uFwVcl.dfm:VCL uFwVcl.pas:VCL',
    V169Rows(FPrj, FPrjWork, SQL_FW));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169StoreFwRec2Test);

end.
