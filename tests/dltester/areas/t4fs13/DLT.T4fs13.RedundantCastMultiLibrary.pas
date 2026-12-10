unit DLT.T4fs13.RedundantCastMultiLibrary;

/// <summary>Twin of run_redundant_cast_multi_library.ps1 (lane 151 RC): the platform library that `lint --fix --fix-rule redundant-cast` reads when no --library-db is given. M0 no manifest beside the engine (the NOTE names no platform library, the library cast stays refused); M1 two Win32 library sections with the cast's type only in the second (the default plan fixes it); M2 default plan equals the explicit A+B plan; M3 the NOTE names both library DBs; M4 section order does not change the plan; M5 controls (--library-db none refuses, string(N) of an Integer is never a fix).</summary>
/// <remarks>Twin of run_redundant_cast_multi_library.ps1; 13 checks as the runner (1:1, same labels). No real DB: the two stand-in libraries are indexed from tests\fixtures\refactor\redcastlib into the scratch folder. The engine (private, no manifest) is COPIED (exe, dlls, castlibs, rules) into the scratch folder so the twin writes its own drag-lint.json beside the copy; run from a neutral cwd. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_redundant_cast_multi_library.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13RedundantCastMultiLibraryTest = class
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
    procedure T1S13RedCastCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdSanA = 'SANITY: library A indexed';
  IdSanB = 'SANITY: library B indexed';
  IdSanP = 'SANITY: project indexed';
  IdSanM0 = 'SANITY M0: plan parsed';
  IdM0 = 'M0  no manifest: NOTE says no platform library is named';
  IdM0b = 'M0b no manifest: the library cast is NOT fixed';
  IdSanE = 'SANITY: explicit A+B fixes the library cast';
  IdM1 = 'M1  two Win32 library sections, type only in the 2nd: default plan fixes the cast';
  IdM2 = 'M2  default plan equals the explicit A+B plan';
  IdM3 = 'M3  NOTE names both library DBs';
  IdM4 = 'M4  section order does not change the plan';
  IdM5 = 'M5  CONTROL: --library-db none does not fix the library cast';
  IdM5b = 'M5b CONTROL: string(N) of an Integer is never a fix';

type
  /// One `lint --fix --fix-rule redundant-cast` plan: parsed JSON, fix lines (sorted), stderr.
  TPlan = record
    Parsed: Boolean;
    Lines: TArray<Integer>;
    Err: string;
    function Has(pLine: Integer): Boolean;
    function Joined: string;
  end;

function TPlan.Has(pLine: Integer): Boolean;
begin
  Result:= False;
  if Parsed then
    for var L: Integer in Lines do
      if L = pLine then
        Exit(True);
end;

function TPlan.Joined: string;
begin
  Result:= '';
  for var L: Integer in Lines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

function LineNo(const pFile, pRx: string): Integer;
begin
  Result:= 0;
  var Ls: TArray<string>:= TFile.ReadAllText(pFile).Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], pRx) then
      Exit(I + 1);
end;

procedure CopyEngine(const pSrcExe, pDestDir: string);
begin
  var SrcDir: string:= TPath.GetDirectoryName(pSrcExe);
  TDirectory.CreateDirectory(pDestDir);
  TFile.Copy(pSrcExe, TPath.Combine(pDestDir, 'drag-lint.exe'), True);
  for var Pat: string in ['*.dll', '*.castlib'] do
    for var F: string in TDirectory.GetFiles(SrcDir, Pat) do
      TFile.Copy(F, TPath.Combine(pDestDir, TPath.GetFileName(F)), True);
  if TDirectory.Exists(TPath.Combine(SrcDir, 'rules')) then
    TDirectory.Copy(TPath.Combine(SrcDir, 'rules'), TPath.Combine(pDestDir, 'rules'));
end;

procedure WriteManifest(const pManifest, pOutSlash: string; const pDbs: TArray<string>);
begin
  var Secs: string:= '';
  for var I: Integer:= 0 to High(pDbs) do
    Secs:= Secs + (if Secs = '' then '' else ', ') + '{ "name": "Lib' + IntToStr(I + 1) + '", "db": "' + pDbs[I] + '", "source": "registry-libraries", "platforms": ["Win32"] }';
  TFile.WriteAllText(pManifest, '{ "settings": { "defaultPlatform": "Win32", "maxJobs": 1 }, "indexes": { "outDir": "' + pOutSlash + '", "sections": [ ' + Secs + ' ] } }'#13#10, TEncoding.ASCII);
end;

function RunPlan(const pExe, pCwd, pDb, pProj: string; const pExtra: TArray<string>): TPlan;
begin
  var Args: TArray<string>:= ['lint', '--fix', '--fix-rule', 'redundant-cast', '--db', TT4fDb.Guard(pDb), '--project', pProj, '--platform', 'win32', '--format', 'json'] + pExtra;
  var R: TDLProcResult:= TDLProcess.Run(pExe, Args, pCwd);
  Result.Err:= R.StdErr;
  Result.Lines:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Trim);
  try
    Result.Parsed:= J <> nil;
    if (J is TJSONObject) and (TJSONObject(J).GetValue('fixes') is TJSONArray) then
      for var Fx: TJSONValue in TJSONArray(TJSONObject(J).GetValue('fixes')) do
        Result.Lines:= Result.Lines + [StrToIntDef(TJSONObject(Fx).GetValue('line').Value, 0)];
    TArray.Sort<Integer>(Result.Lines);
  finally
    J.Free;
  end;
end;

procedure TDLT4fs13RedundantCastMultiLibraryTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-redcast');
  try
    var Eng: string:= TPath.Combine(Fx.P('eng'), 'drag-lint.exe');
    CopyEngine(TT3.Exe, Fx.P('eng'));
    TDirectory.CreateDirectory(Fx.P('out'));
    TDirectory.CreateDirectory(Fx.P('cwd'));
    var OutSlash: string:= Fx.P('out').Replace('\', '/');
    var Manifest: string:= TPath.Combine(Fx.P('eng'), 'drag-lint.json');
    Fx.CopyFixture('tests\fixtures\refactor\redcastlib', 'rc');
    TDirectory.CreateDirectory(Fx.P('l1'));
    TDirectory.CreateDirectory(Fx.P('l2'));
    TFile.Copy(Fx.P('rc\lib\LibOther.pas'), Fx.P('l1\LibOther.pas'));
    TFile.Copy(Fx.P('rc\lib\LibTypes.pas'), Fx.P('l2\LibTypes.pas'));
    var LibA: string:= TT4fDb.Guard(Fx.P('out\libfirst.sqlite'));
    var LibB: string:= TT4fDb.Guard(Fx.P('out\library-Win32.sqlite'));
    var Db: string:= TT4fDb.Guard(Fx.P('rc\p.sqlite'));
    var Proj: string:= Fx.P('rc\RcLib.dproj');
    var Cwd: string:= Fx.P('cwd');
    WriteManifest(Manifest, OutSlash, []);
    FRec.Add(IdSanA, TDLProcess.Run(Eng, ['index', Fx.P('l1'), '--db', LibA, '--library-db', 'none'], Cwd).ExitCode = 0);
    FRec.Add(IdSanB, TDLProcess.Run(Eng, ['index', Fx.P('l2'), '--db', LibB, '--library-db', 'none'], Cwd).ExitCode = 0);
    FRec.Add(IdSanP, TDLProcess.Run(Eng, ['index', '--project', Proj, '--db', Db, '--library-db', LibA, '--library-db', LibB], Cwd).ExitCode = 0);
    var CastLine: Integer:= LineNo(Fx.P('rc\RcLibUse.pas'), 'TLibCls\(LC\)');
    var NoneLine: Integer:= LineNo(Fx.P('rc\RcLibUse.pas'), 'string\(N\)');

    TFile.Delete(Manifest);
    var M0: TPlan:= RunPlan(Eng, Cwd, Db, Proj, []);
    FRec.Add(IdSanM0, M0.Parsed, M0.Err);
    FRec.Add(IdM0, TRegEx.IsMatch(M0.Err, 'NOTE:.*names no platform library'), M0.Err);
    FRec.Add(IdM0b, not M0.Has(CastLine), 'lines=' + M0.Joined);

    WriteManifest(Manifest, OutSlash, ['libfirst.sqlite', 'library-Win32.sqlite']);
    var Expl: TPlan:= RunPlan(Eng, Cwd, Db, Proj, ['--library-db', LibA, '--library-db', LibB]);
    FRec.Add(IdSanE, Expl.Has(CastLine), 'lines=' + Expl.Joined + ' err=' + Expl.Err);
    var Dflt: TPlan:= RunPlan(Eng, Cwd, Db, Proj, []);
    FRec.Add(IdM1, Dflt.Has(CastLine), 'lines=' + Dflt.Joined + ' err=' + Dflt.Err);
    FRec.Add(IdM2, Dflt.Joined = Expl.Joined, 'default=' + Dflt.Joined + ' explicit=' + Expl.Joined);
    FRec.Add(IdM3, Dflt.Err.Contains('libfirst.sqlite') and Dflt.Err.Contains('library-Win32.sqlite'), Dflt.Err);
    WriteManifest(Manifest, OutSlash, ['library-Win32.sqlite', 'libfirst.sqlite']);
    var Swap: TPlan:= RunPlan(Eng, Cwd, Db, Proj, []);
    FRec.Add(IdM4, Swap.Joined = Dflt.Joined, 'swapped=' + Swap.Joined + ' default=' + Dflt.Joined);
    var None: TPlan:= RunPlan(Eng, Cwd, Db, Proj, ['--library-db', 'none']);
    FRec.Add(IdM5, None.Parsed and not None.Has(CastLine), 'lines=' + None.Joined);
    var Hit: Integer:= 0;
    for var P: TPlan in [M0, Expl, Dflt, Swap, None] do
      if P.Has(NoneLine) then
        Inc(Hit);
    FRec.Add(IdM5b, Hit = 0, 'line=' + IntToStr(NoneLine));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13RedundantCastMultiLibraryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13RedundantCastMultiLibraryTest.T1S13RedCastCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S13RedCastCheck', [IdSanA, IdSanB, IdSanP, IdSanM0, IdM0, IdM0b, IdSanE, IdM1, IdM2, IdM3, IdM4, IdM5, IdM5b]);
  TDUnitX.RegisterTestFixture(TDLT4fs13RedundantCastMultiLibraryTest);

end.
