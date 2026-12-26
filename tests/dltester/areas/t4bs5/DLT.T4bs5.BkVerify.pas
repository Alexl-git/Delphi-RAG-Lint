unit DLT.T4bs5.BkVerify;

/// <summary>Twin of run_v152_BK-VERIFY.ps1 (1.52 BK-VERIFY, B05, U8): the rename test seam DRAGLINT_RENAME_TEST_UNGATED=1 covers a fixture under the system temp folder (%TMP% = LocalAppData\Temp while %TEMP% = C:\TEMP) -- without it the const-casing naming fix is refused [no-library] and nothing is written; the same seam lifts BK-GATE B23's no-project refusal of an indexed redundant-as-tobject fix.</summary>
/// <remarks>Same 5 checks as the runner (A0, A2, A1, B2, B1). Every engine call is a SPAWNED engine (DLT.T3s1.Common); the seam and TEMP / TMP are set in this process around the spawns and restored. The A fixture lives in a uniquely named folder under %LOCALAPPDATA%\Temp (the point of the check) and is deleted in a finally. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-VERIFY.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5BkVerifyTest = class
  strict private
    FRec: TC4Rec;
    procedure ArmA(pFx: TC4Fx);
    procedure ArmB(pFx: TC4Fx);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1BkVerifyCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

const
  SeamVar = 'DRAGLINT_RENAME_TEST_UNGATED';
  UnitText = 'unit uSeamTmp;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  StationType_Operator = 1;'#13#10#13#10'function Total: Integer;'#13#10#13#10 +
    'implementation'#13#10#13#10'function Total: Integer;'#13#10'begin'#13#10'  Result:= StationType_Operator;'#13#10'end;'#13#10#13#10'end.'#13#10;
  DprText = 'program SeamTmp;'#13#10'uses'#13#10'  uSeamTmp in ''uSeamTmp.pas'';'#13#10'begin'#13#10'end.'#13#10;

/// <summary>Sets or clears an environment variable of this process (nil clears).</summary>
/// <param name="pName">Variable name.</param>
/// <param name="pValue">Value; empty clears it.</param>
procedure SetEnv(const pName, pValue: string);
begin
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

procedure TDLT4bs5BkVerifyTest.ArmA(pFx: TC4Fx);
begin
  var SavedTemp: string:= GetEnvironmentVariable('TEMP');  // dl-hyg:ok BK-VERIFY check subject: the runner sets TEMP / TMP on purpose to prove the rename seam covers the system temp folder (%TMP%), restored in a finally
  var SavedTmp: string:= GetEnvironmentVariable('TMP');  // dl-hyg:ok BK-VERIFY check subject: the runner sets TEMP / TMP on purpose to prove the rename seam covers the system temp folder (%TMP%), restored in a finally
  var SavedSeam: string:= GetEnvironmentVariable(SeamVar);
  var TmpRoot: string:= TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), 'Temp');
  var Work: string:= TPath.Combine(TmpRoot, 'dl-bkverify-' + TGuid.NewGuid.ToString.Replace('{', '').Replace('}', '').Replace('-', ''));
  TDirectory.CreateDirectory(Work);
  try
    SetEnv('TEMP', 'C:\TEMP');  // dl:ok hardcoded-absolute-path@f7fc -- REVIEWED 2026-12-06 DTEST4B: literal data of the runner check (fixture text or tool path the runner names), not opened as a path by the twin  // dl-hyg:ok BK-VERIFY check subject: the runner sets TEMP / TMP on purpose to prove the rename seam covers the system temp folder (%TMP%), restored in a finally
    SetEnv('TMP', TmpRoot);
    FRec.Add('A0 premise: fixture outside C:\TEMP and %TEMP%', not Work.StartsWith('C:\TEMP\', True), Work);  // dl:ok hardcoded-absolute-path@d2d6 -- REVIEWED 2026-12-06 DTEST4B: literal data of the runner check (fixture text or tool path the runner names), not opened as a path by the twin  // dl-hyg:ok BK-VERIFY check subject: the runner sets TEMP / TMP on purpose to prove the rename seam covers the system temp folder (%TMP%), restored in a finally
    var U: string:= TPath.Combine(Work, 'uSeamTmp.pas');
    var Dpr: string:= TPath.Combine(Work, 'SeamTmp.dpr');
    var Db: string:= TPath.Combine(Work, 's.sqlite');
    var Reset: TProc:=
      procedure
      begin
        TFile.WriteAllText(U, UnitText, TEncoding.ASCII);
        TFile.WriteAllText(Dpr, DprText, TEncoding.ASCII);
        System.SysUtils.DeleteFile(Db);
        TT3.Go(pFx, ['index', '--project', Dpr, '--db', Db, '--library-db', 'none']);
      end;
    var Fix: TFunc<string>:=
      function: string
      begin
        Result:= TT3.Go(pFx, ['lint', '--file', U, '--db', Db, '--library-db', 'none', '--fix', '--fix-line', '6', '--fix-rule', 'const-casing', '--enable', 'const-casing', '--apply',
          '--no-compile-gate']).Both;
      end;
    Reset();
    SetEnv(SeamVar, '');
    var O: string:= Fix();
    var T: string:= TFile.ReadAllText(U);
    FRec.Add('A2 control: without the seam the naming fix is refused [no-library], nothing written',
      TT4s.Rx(O, 'refused \[no-library\]') and T.Contains('StationType_Operator = 1;'), O);
    Reset();
    SetEnv(SeamVar, '1');
    O:= Fix();
    T:= TFile.ReadAllText(U);
    FRec.Add('A1 with the seam under %TMP%: StationTypeOperator written at declaration and use',
      T.Contains('  StationTypeOperator = 1;') and T.Contains('Result:= StationTypeOperator;') and not T.Contains('StationType_Operator'), O);
  finally
    SetEnv('TEMP', SavedTemp);
    SetEnv('TMP', SavedTmp);
    SetEnv(SeamVar, SavedSeam);
    TDirectory.Delete(Work, True);
  end;
end;

procedure TDLT4bs5BkVerifyTest.ArmB(pFx: TC4Fx);
begin
  var SavedSeam: string:= GetEnvironmentVariable(SeamVar);
  var WorkB: string:= pFx.P('b');
  TDirectory.CreateDirectory(WorkB);
  try
    var Ub: string:= TPath.Combine(WorkB, 'GfUnit.pas');
    var DbB: string:= TPath.Combine(WorkB, 'b.sqlite');
    var Fix: TFunc<TArray<string>>:=
      function: TArray<string>
      begin
        TFile.Copy(TDLPaths.Repo('tests\fixtures\refactor\gatefix\GfUnit.pas'), Ub, True);
        System.SysUtils.DeleteFile(DbB);
        TT3.Go(pFx, ['index', WorkB, '--db', DbB]);
        var R: TDLProcResult:= TT3.Go(pFx, ['lint', '--in', Ub, '--db', DbB, '--enable', 'redundant-as-tobject', '--fix', '--fix-rule', 'redundant-as-tobject',
          '--fix-line', '27', '--apply', '--no-backup']);
        Result:= [IntToStr(R.ExitCode), R.Both, TFile.ReadAllLines(Ub)[26].Trim];
      end;
    SetEnv(SeamVar, '');
    var R1: TArray<string>:= Fix();
    FRec.Add('B2 control: seam OFF -> REFUSED (no-project), line 27 untouched', TT4s.Rx(R1[1], 'REFUSED \(no-project\)') and (R1[2] = 'Take(P as TObject);'),
      'exit ' + R1[0] + ' line=' + R1[2] + ' ' + R1[1]);
    SetEnv(SeamVar, '1');
    R1:= Fix();
    FRec.Add('B1 seam ON -> written (Take(P);), exit 0', (R1[0] = '0') and (R1[2] = 'Take(P);'), 'exit ' + R1[0] + ' line=' + R1[2] + ' ' + R1[1]);
  finally
    SetEnv(SeamVar, SavedSeam);
  end;
end;

procedure TDLT4bs5BkVerifyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5verify');
  try
    ArmA(Fx);
    ArmB(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5BkVerifyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5BkVerifyTest.T1BkVerifyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BkVerifyCheck', ['A0 premise: fixture outside C:\TEMP and %TEMP%',
    'A2 control: without the seam the naming fix is refused [no-library], nothing written',
    'A1 with the seam under %TMP%: StationTypeOperator written at declaration and use',
    'B2 control: seam OFF -> REFUSED (no-project), line 27 untouched', 'B1 seam ON -> written (Take(P);), exit 0']);
  TDUnitX.RegisterTestFixture(TDLT4bs5BkVerifyTest);

end.
