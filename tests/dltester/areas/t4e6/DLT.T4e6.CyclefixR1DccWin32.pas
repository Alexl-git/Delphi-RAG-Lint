unit DLT.T4e6.CyclefixR1DccWin32;

/// <summary>Twin of run_cyclefix_r1_dcc_win32.ps1: `cycles --fix` on a real Win32 project (tests\fixtures\cyclefix\r1extend):
/// the untouched copy builds for Win32 into a 32-bit PE, the dry run echoes the platform, `--fix --apply --platform win32`
/// passes its own Win32 compile gate, the followed copy builds again and prints byte-identical output.</summary>
/// <remarks>FIXDCC + ENGDCC: every msbuild runs through TT4e6.GatedBat with the runner's exact lines (cd + msbuild /v:minimal)
/// in a TT4e6Fx scratch copy; the compile-gated `--fix --apply` runs the engine exe through TT4eDcc.GatedRun; index and the dry
/// runs run in process (TT4e6Fx.Run, scratch DB). Program output is compared as decoded text (the runner compares base64 of the
/// bytes). 10 checks -> 10 tests. A SKIP of the runner (RAD Studio missing) passes every test with its SKIP text.
/// Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_r1_dcc_win32.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixR1DccWin32Test = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds (gated), runs the dry runs and the gated apply once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixR1DccWin32Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e6.Common;

type
  /// <summary>Invoke-Build's result.</summary>
  TR1Build = record
    Ok: Boolean;
    Errors: string;
  end;

const
  FIXTURE = 'tests\fixtures\cyclefix\r1extend';
  NO_EXE = '<no exe>';
  MACHINE_I386 = $014C;
  MACHINE_AMD64 = $8664;
  PE_POINTER_AT = $3C;
  PE_MACHINE_OFFSET = 4;
  DETAIL_MAX = 300;
  DRY_PLATFORMS: array[0..1] of string = ('win32', 'win64');
  C_1A = '1a the untouched copy builds for Win32';
  C_1B = '1b its exe is a 32-bit PE (machine 0x014C)';
  C_PC2 = 'pc2 a Win64 build is NOT machine 0x014C';
  C_2 = '2 dry run --platform win32 echoes platform=win32';
  C_PC1 = 'pc1 dry run --platform win64 echoes platform=win64';
  C_3 = '3 cycles --fix --apply --platform win32 exits 0';
  C_3B = '3b the apply really edited source (>= 1 .pas differs from the untouched copy; else step 5 is vacuous)';
  C_4 = '4 the followed copy builds for Win32 (BUILD_EXITCODE=0, no error E / fatal F)';
  C_4B = '4b it is a 32-bit PE';
  C_5 = '5 its stdout is byte-identical to the untouched Win32 build''s';

function Ids: TArray<string>;
begin
  Result:= [C_1A, C_1B, C_PC2, C_2, C_PC1, C_3, C_3B, C_4, C_4B, C_5];
end;

/// <summary>Copy-Tree: the .pas / .dpr / .dproj files of a folder (top level).</summary>
procedure CopyTree(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
  begin
    var Ext: string:= TPath.GetExtension(F);
    if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  end;
end;

/// <summary>Invoke-Build: gated msbuild of one .dproj for one platform; ok = BUILD_EXITCODE=0 and no error E / fatal F line.</summary>
function InvokeBuild(const pWork, pDproj, pPlatform: string): TR1Build;
begin
  var R: TDLProcResult:= TT4e6.GatedBat(pWork, ['cd /d "' + TPath.GetDirectoryName(pDproj) + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=' + pPlatform + ' /v:minimal "' + pDproj + '"']);
  var Text: string:= R.Both.Replace(#13#10, #10);
  var Errs: TStringList:= TStringList.Create;
  try
    for var M: TMatch in TRegEx.Matches(Text, '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$') do
      if Errs.IndexOf(M.Value.Trim) < 0 then
        Errs.Add(M.Value.Trim);
    Result.Ok:= TRegEx.IsMatch(Text, 'BUILD_EXITCODE=0', [roIgnoreCase]) and (Errs.Count = 0);
    Result.Errors:= string.Join(' | ', Errs.ToStringArray);
  finally
    Errs.Free;
  end;
end;

function ExePath(const pDproj, pPlatform: string): string;
begin
  Result:= TPath.Combine(TPath.GetDirectoryName(pDproj), pPlatform + '\Debug\' + TPath.GetFileNameWithoutExtension(pDproj) + '.exe');
end;

/// <summary>Get-PeMachine: the PE COFF Machine field; 0 when no exe.</summary>
function PeMachine(const pExe: string): Integer;
begin
  if not TFile.Exists(pExe) then
    Exit(0);
  var B: TBytes:= TFile.ReadAllBytes(pExe);
  var Pe: Integer:= PInteger(@B[PE_POINTER_AT])^;
  Result:= PWord(@B[Pe + PE_MACHINE_OFFSET])^;
end;

/// <summary>Invoke-Program: the stdout of the exe run in its own folder, or NO_EXE.</summary>
function InvokeProgram(const pExe: string): string;
begin
  if not TFile.Exists(pExe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(pExe, [], TPath.GetDirectoryName(pExe)).StdOut;
end;

procedure TDLT4e6CyclefixR1DccWin32Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6r1win32');
  try
    try
      var Base: string:= Fx.P('base');
      var Edit: string:= Fx.P('edit');
      CopyTree(TDLPaths.Repo(FIXTURE), Base);
      CopyTree(TDLPaths.Repo(FIXTURE), Edit);
      var Bd: string:= TPath.Combine(Base, 'R1Extend.dproj');
      var Ed: string:= TPath.Combine(Edit, 'R1Extend.dproj');

      var B0: TR1Build:= InvokeBuild(Fx.Work, Bd, 'Win32');
      FRec.Add(C_1A, B0.Ok, B0.Errors);
      var M32: Integer:= PeMachine(ExePath(Bd, 'Win32'));
      FRec.Add(C_1B, M32 = MACHINE_I386, Format('machine=0x%X', [M32]));
      var Out0: string:= InvokeProgram(ExePath(Bd, 'Win32'));

      var B64: TR1Build:= InvokeBuild(Fx.Work, Bd, 'Win64');
      var M64: Integer:= PeMachine(ExePath(Bd, 'Win64'));
      FRec.Add(C_PC2, B64.Ok and (M64 = MACHINE_AMD64), Format('machine=0x%X', [M64]));

      var Db: string:= Fx.P('edit.sqlite');
      Fx.Run(['index', '--project', Ed, '--db', Db]);
      Fx.OutOnly:= True;
      try
        for var Pl: string in DRY_PLATFORMS do
        begin
          var D: TC4Res:= Fx.Run(['cycles', '--db', Db, '--fix', '--project', Ed, '--platform', Pl, '--library-db', 'none',
            '--format', 'json']);
          var J: TJSONValue:= TJSONValue.ParseJSONValue(D.Out.Trim);
          try  // dl:ok nested-try-depth@c3b7 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
            var Plat: string:= '';
            if J is TJSONObject then
              Plat:= J.GetValue<string>('platform', '');
            FRec.Add((if Pl = 'win32' then C_2 else C_PC1), (D.Code = 0) and (J <> nil) and (Plat = Pl),
              'exit=' + D.Code.ToString + ' platform=' + Plat);
          finally
            J.Free;
          end;
        end;
      finally
        Fx.OutOnly:= False;
      end;

      var Ap: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--apply', '--no-backup',
        '--build-timeout', '600', '--cycle', '1', '--platform', 'win32', '--project', Ed, '--db', Db, '--library-db', 'none'],
        Fx.Work);
      var ApText: string:= Ap.StdOut.Replace(#13#10, ' | ').Replace(#10, ' | ');
      FRec.Add(C_3, Ap.ExitCode = 0, 'exit=' + Ap.ExitCode.ToString + ' ' + ApText.Substring(0, DETAIL_MAX));
      var Changed: TArray<string>:= [];
      for var F: string in TDirectory.GetFiles(Edit, '*.pas') do
        if TFile.ReadAllText(F) <> TFile.ReadAllText(TPath.Combine(Base, TPath.GetFileName(F))) then
          Changed:= Changed + [TPath.GetFileName(F)];
      FRec.Add(C_3B, Length(Changed) >= 1, string.Join(',', Changed));
      var B1: TR1Build:= InvokeBuild(Fx.Work, Ed, 'Win32');
      FRec.Add(C_4, B1.Ok, B1.Errors);
      FRec.Add(C_4B, PeMachine(ExePath(Ed, 'Win32')) = MACHINE_I386);
      var Out1: string:= InvokeProgram(ExePath(Ed, 'Win32'));
      FRec.Add(C_5, (Out0 <> NO_EXE) and (Out1 = Out0), 'before=[' + Out0 + '] after=[' + Out1 + ']');
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixR1DccWin32Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixR1DccWin32Test.TT4e6CyclefixR1DccWin32Check(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixR1DccWin32Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixR1DccWin32Test);

end.
