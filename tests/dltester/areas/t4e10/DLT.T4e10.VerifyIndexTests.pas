unit DLT.T4e10.VerifyIndexTests;

/// <summary>Twin of run_verify_index_tests.ps1: builds tests\VerifyIndexTests.dpr (the pure tests of DRagLint.CLI.VerifyIndex) and runs it.</summary>
/// <remarks>FIXDCC: the build runs through TT4e10.GatedBat (gated; a .cfg beside a copy of the dpr carries the search path; output in a scratch folder). rsvars missing -> the runner's FATAL exit 2, here a SKIP pass. 2 checks (build exit 0, harness exit 0) -> 2 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_verify_index_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10VerifyIndexTestsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10VerifyIndexCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e10.Common;

const
  TAIL_LINES = 4;
  RUN_TIMEOUT_MS = 300000;
  C_BUILD = 'VerifyIndexTests builds (runner exit 2 otherwise)';
  C_RUN = 'VerifyIndexTests exit 0 (runner exit 1 otherwise)';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_RUN];
end;

procedure TDLT4e10VerifyIndexTestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10vit');
  try
    try
      if not TT4eDcc.Available then
      begin
        FRec.Add(C_BUILD, True, 'SKIP: no rsvars');
        FRec.Add(C_RUN, True, 'SKIP: no rsvars');
        Exit;
      end;
      var Dpr: string:= TDLPaths.Repo('tests\VerifyIndexTests.dpr');
      var Work: string:= Fx.P('w');
      var DcuDir: string:= TPath.Combine(Work, 'dcu');
      TDirectory.CreateDirectory(DcuDir);
      var Dirs: TStringList:= TStringList.Create;
      try
        for var D: string in TDirectory.GetDirectories(TDLPaths.Repo('src'), '*', TSearchOption.soAllDirectories) do
          if Length(TDirectory.GetFiles(D, '*.pas')) > 0 then
            Dirs.Add(D);
        Dirs.Add(TDLPaths.Repo('third_party\delphi-tree-sitter'));
        TFile.Copy(Dpr, TPath.Combine(Work, 'VerifyIndexTests.dpr'), True);
        TFile.WriteAllText(TPath.Combine(Work, 'VerifyIndexTests.cfg'), '-NSSystem;Winapi;System.Win;Data;Data.Win'#13#10 +
          '-U"' + string.Join(';', Dirs.ToStringArray) + '"'#13#10'-E"' + Work + '"'#13#10'-N0"' + DcuDir + '"'#13#10, TEncoding.ASCII);
      finally
        Dirs.Free;
      end;
      var B: TDLProcResult:= TT4e10.GatedBat(Work, 'build.bat', ['cd /d "' + Work + '"', 'dcc64 -B VerifyIndexTests.dpr']);
      var Built: Boolean:= TT4e10.Tail(B.StdOut, 1) <> '';
      Built:= Built and (Pos('BUILD_EXITCODE=0', B.StdOut) > 0) and TFile.Exists(TPath.Combine(Work, 'VerifyIndexTests.exe'));  // dl:ok pos-for-contains@81b6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner Pos test one-to-one
      FRec.Add(C_BUILD, Built, TT4e10.Tail(B.StdOut, TAIL_LINES));
      if not Built then
      begin
        FRec.Add(C_RUN, False, 'not reached: the build failed');
        Exit;
      end;
      for var Dll: string in TDirectory.GetFiles(TDLPaths.Repo('third_party\dll-win64'), '*.dll') do
        TFile.Copy(Dll, TPath.Combine(Work, TPath.GetFileName(Dll)), True);
      var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(Work, 'VerifyIndexTests.exe'), [], Work, RUN_TIMEOUT_MS);
      FRec.Add(C_RUN, R.ExitCode = 0, 'exit ' + R.ExitCode.ToString + ' ' + TT4e10.Tail(R.Both, TAIL_LINES));
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e10VerifyIndexTestsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10VerifyIndexTestsTest.TT4e10VerifyIndexCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10VerifyIndexCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10VerifyIndexTestsTest);

end.
