unit DLT.T4e1.MsBuildHygiene;

/// <summary>Hygiene test of the t4e build helper: TT4eDcc.MsBuild must not leave its wrapper batch file next to the project it builds.</summary>
/// <remarks>1.69 TEST-CONV4 task C: a run of the t4e twins left an untracked src\tools\view-host\t4e_msbuild.bat in the working tree (seen in 4 lanes). The wrapper now lives under the temp folder and is deleted after the build. Category t4e1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TT4eDcc.MsBuild leaves no t4e_msbuild*.bat in the project folder.</summary>
  [TestFixture]
  [Category('t4e1')]
  TDLT4e1MsBuildHygieneTest = class
  public
    /// <summary>Builds a one-line dummy .dproj in a scratch folder; the build may fail, only the folder content is asserted.</summary>
    [Test]
    procedure MsBuildLeavesNoWrapperBatInProjectFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4e.Dcc;

procedure TDLT4e1MsBuildHygieneTest.MsBuildLeavesNoWrapperBatInProjectFolder;
begin
  var Dir: string:= TPath.Combine(TPath.GetTempPath, 't4e_hyg_' + TGUID.NewGuid.ToString.Substring(1, 8));  // dl:ok magic-literal@6f26 -- REVIEWED 2026-12-15 v169 INT-ROLL6: start and length of the 8 hex characters cut from a GUID for a unique name
  TDirectory.CreateDirectory(Dir);
  try
    var Proj: string:= TPath.Combine(Dir, 'Hyg.dproj');
    TFile.WriteAllText(Proj, '<Project/>', TEncoding.ASCII);
    TT4eDcc.MsBuild(Proj, 'Debug', 'Win32');
    Assert.AreEqual<Integer>(0, Length(TDirectory.GetFiles(Dir, 't4e_msbuild*.bat')), 'wrapper bat left in the project folder');
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT4e1MsBuildHygieneTest);

end.
