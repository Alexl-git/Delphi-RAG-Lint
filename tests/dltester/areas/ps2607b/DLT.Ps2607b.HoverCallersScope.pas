unit DLT.Ps2607b.HoverCallersScope;

/// <summary>Twin of run_hover_callers_scope_guard.ps1 (owner, 2026-08-18): the hover popup's "CALLED FROM" list must hold call sites of the HOVERED symbol, not of every symbol sharing its name. The CallerFilterHarness is built with dcc64 (Win64 Debug) and its key=value output is read: case A the fail-open fallback is gone (NEW 0 rows while the OLD policy lists 3), B an exact resolved edge wins and keeps the full path, C the class-qualified line still works, D the instance-variable calls are still listed (positive control), E one call site is listed once, F a dotted unit name does not confuse the qualifier.</summary>
/// <remarks>All 16 checks of the runner, one test case each (the ids are the runner's messages). No engine is run, so a stub engine changes nothing; the red side is the OLD-policy discrimination of case A plus a harness that does not build. The harness is built into a scratch folder (the runner wrote its Win64\Debug folder inside the repo fixture folder). Category ps2607b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_hover_callers_scope_guard.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@7eb1 -- REVIEWED 2026-12-23 PS26-07B: DUnitX fixture shape: the runner calls SetupFixture, TearDownFixture and the provider test by RTTI, the recorder holds the verdicts
  [Category('ps2607b')]
  TDLPs2607bHoverCallersScopeTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Builds and runs the harness once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1HoverCallersScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  DLT.T2c4.Common,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-23 PS26-07B: the RAD Studio 37.0 install path is fixed on every build box (as in delphi-build)
  ID_BUILD = 'CallerFilterHarness.dpr builds (Win64 Debug)';
  ID_RAN = 'harness ran to completion';
  ID_A_QUAL = 'class qualifier is TEurekaExceptionInfo.Create';
  ID_A_NEW = 'NEW returns no callers';
  ID_A_SRC = 'NEW reports it as "name resolves elsewhere"';
  ID_A_OLD = 'OLD policy DID list the unrelated Creates (guard discriminates)';
  ID_B_NEW = 'NEW returns exactly the one real caller';
  ID_B_SRC = 'NEW reports source=resolved';
  ID_B_PATH = 'NEW keeps the FULL path, not the resolved bare name';
  ID_C_NEW = 'NEW finds it by class qualifier';
  ID_C_SRC = 'NEW reports source=classqual';
  ID_D_NEW = 'NEW keeps both instance-var call sites';
  ID_D_SRC = 'NEW reports source=unresolvedall';
  ID_E = 'duplicate (file,line) collapsed';
  ID_F_QUAL = 'DRagLint.LSP.Server.TLSPServer.HandleHover -> TLSPServer.HandleHover';
  ID_F_FREE = 'a free routine keeps its Unit.Routine form';

/// <summary>Builds the harness into pOutDir with dcc64 exactly as the runner does (cd to the fixture folder, -U the plugin folder).</summary>
/// <param name="pOutDir">Scratch output folder (exe and dcu).</param>
/// <returns>The build log text, ending in BUILD_EXITCODE=n.</returns>
function BuildHarness(const pOutDir: string): string;
begin
  var FixtureDir: string:= TDLPaths.Repo('tests\autotest\fixtures\callerfilter');
  var PluginDir: string:= TDLPaths.Repo('src\delphi-plugin');
  TDirectory.CreateDirectory(pOutDir);
  var Bat: string:= TPath.Combine(pOutDir, 'build_harness.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /d "' + FixtureDir + '"'#13#10 +
    'dcc64 -CC -U"' + PluginDir + '" -E"' + pOutDir + '" -N0"' + pOutDir + '" CallerFilterHarness.dpr'#13#10 +
    'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], pOutDir).Both;
end;

/// <summary>The key=value lines of the harness output.</summary>
/// <param name="pOut">The harness stdout and stderr.</param>
/// <returns>A new dictionary; the caller frees it.</returns>
function ParseKv(const pOut: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
  begin
    var Eq: Integer:= L.IndexOf('=');
    if Eq < 1 then
      Continue;
    var K: string:= L.Substring(0, Eq).Trim;
    var Ok: Boolean:= True;
    for var Ch: Char in K do
      if not (CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.'])) then
      begin
        Ok:= False;
      end;
    if Ok then
      Result.AddOrSetValue(K, L.Substring(Eq + 1).Trim);
  end;
end;

/// <summary>The value of pKey, or '' when the harness printed none (a PowerShell hashtable miss is $null, which equals nothing).</summary>
function Got(pKv: TDictionary<string, string>; const pKey: string): string;
begin
  if not pKv.TryGetValue(pKey, Result) then
    Result:= '';
end;

procedure TDLPs2607bHoverCallersScopeTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1HoverCallersScopeCheck');
  var Work: string:= TDLWorkDir.New('ps2607b-hover');
  try
    var OutDir: string:= TPath.Combine(Work, 'Win64\Debug');
    var Log: string:= BuildHarness(OutDir);
    var BuildOk: Boolean:= ContainsStr(Log, 'BUILD_EXITCODE=0') and not ContainsStr(Log, 'Error:');
    var Lines: TArray<string>:= Log.Replace(#13#10, #10).Split([#10], TStringSplitOptions.ExcludeEmpty);
    var Tail: string:= '';
    for var I: Integer:= Length(Lines) - 6 to High(Lines) do
      if I >= 0 then
        Tail:= Tail + (if Tail = '' then '' else ' | ') + Lines[I];
    FRec.Add(ID_BUILD, BuildOk, Tail);
    var Exe: string:= TPath.Combine(OutDir, 'CallerFilterHarness.exe');
    var Out: string:= '';
    if BuildOk and TFile.Exists(Exe) then
      Out:= TDLProcess.Run(Exe, [], OutDir).Both;
    var Kv: TDictionary<string, string>:= ParseKv(Out);
    try
      FRec.Add(ID_RAN, ContainsStr(Out, 'DONE'), Copy(Out, 1, 200));
      // case A: the reported defect
      FRec.Add(ID_A_QUAL, SameText(Got(Kv, 'A.classqual'), 'TEurekaExceptionInfo.Create'), 'got: ' + Got(Kv, 'A.classqual'));
      FRec.Add(ID_A_NEW, SameText(Got(Kv, 'A.new.count'), '0'), 'got: ' + Got(Kv, 'A.new.count'));
      FRec.Add(ID_A_SRC, SameText(Got(Kv, 'A.new.source'), 'noneresolved'), 'got: ' + Got(Kv, 'A.new.source'));
      FRec.Add(ID_A_OLD, SameText(Got(Kv, 'A.old.count'), '3'), 'got: ' + Got(Kv, 'A.old.count'));
      // case B: a real resolved hit
      FRec.Add(ID_B_NEW, SameText(Got(Kv, 'B.new.count'), '1'), 'got: ' + Got(Kv, 'B.new.count'));
      FRec.Add(ID_B_SRC, SameText(Got(Kv, 'B.new.source'), 'resolved'), 'got: ' + Got(Kv, 'B.new.source'));
      FRec.Add(ID_B_PATH, SameText(Got(Kv, 'B.new.path'), 'C:\Proj\uUse.pas'), 'got: ' + Got(Kv, 'B.new.path'));
      // case C: resolver blind, class-qualified text still works
      FRec.Add(ID_C_NEW, SameText(Got(Kv, 'C.new.count'), '1'), 'got: ' + Got(Kv, 'C.new.count'));
      FRec.Add(ID_C_SRC, SameText(Got(Kv, 'C.new.source'), 'classqual'), 'got: ' + Got(Kv, 'C.new.source'));
      // case D: positive control
      FRec.Add(ID_D_NEW, SameText(Got(Kv, 'D.new.count'), '2'), 'got: ' + Got(Kv, 'D.new.count'));
      FRec.Add(ID_D_SRC, SameText(Got(Kv, 'D.new.source'), 'unresolvedall'), 'got: ' + Got(Kv, 'D.new.source'));
      // case E: de-duplication
      FRec.Add(ID_E, SameText(Got(Kv, 'E.new.count'), '1'), 'got: ' + Got(Kv, 'E.new.count'));
      // case F: dotted unit names
      FRec.Add(ID_F_QUAL, SameText(Got(Kv, 'F.classqual'), 'TLSPServer.HandleHover'), 'got: ' + Got(Kv, 'F.classqual'));
      FRec.Add(ID_F_FREE, SameText(Got(Kv, 'F.free'), 'MyUnit.SomeFreeRoutine'), 'got: ' + Got(Kv, 'F.free'));
    finally
      Kv.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2607bHoverCallersScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2607bHoverCallersScopeTest.T1HoverCallersScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HoverCallersScopeCheck', [ID_BUILD, ID_RAN, ID_A_QUAL, ID_A_NEW, ID_A_SRC, ID_A_OLD, ID_B_NEW, ID_B_SRC, ID_B_PATH,
    ID_C_NEW, ID_C_SRC, ID_D_NEW, ID_D_SRC, ID_E, ID_F_QUAL, ID_F_FREE]);
  TDUnitX.RegisterTestFixture(TDLPs2607bHoverCallersScopeTest);

end.
