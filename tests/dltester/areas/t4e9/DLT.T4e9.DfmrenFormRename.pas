unit DLT.T4e9.DfmrenFormRename;

/// <summary>Twin of run_v151_DFMREN_form_rename.ps1: wave v151 lane DFMREN (P16): `rename --apply --project` of a form component rewrites the field, every code reference, `object Name: TType`, `FocusControl = Name` and the descendant's `inherited Name`, passes the compile gate (report on stderr), and the built program loads every form with the field bound; a string that names the component refuses [name-in-string] (exit 2, nothing written); a frame component overridden under `inline` refuses [dfm-name-unbound].</summary>
/// <remarks>ENGDCC: the gated renames run through TT4eDcc.GatedRun on TDLPaths.EngineExe (the engine compiles through its gate); the --plan rename and the library index run ungated (no compiler). Fixture copies and the vclstub library DB live in a TC4Fx scratch folder. rsvars.bat missing -> the runner SKIP for every id. 20 checks -> 20 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_DFMREN_form_rename.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9DfmrenFormRenameTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9DfmrenFormRenameCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.DateUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  FIXTURE = 'tests\autotest\fixtures\v151-DFMREN';
  BUILD_TIMEOUT_S = 600;
  BTN_QNAME = 'FrMain.TFrmMain.BtnGo';

type
  /// <summary>New-Case's result.</summary>
  TDrCase = record
    Dir, Db, Proj: string;
  end;

function CId(const pCode: string): string;
const
  NAMES: array[0..19] of string = ('a1 applied: exit 0', 'a2 the field', 'a3 the method body', 'a4 the descendant''s code',
    'a5 the other unit''s qualified refs', 'a6 object header in the form', 'a7 property value in the form',
    'a8 a caption string stays', 'a9 the descendant form''s inherited header', 'a10 no BtnGo token is left outside the caption',
    'a11 compile gate report of build 1 on stderr', 'a12 compile gate report of build 2 on stderr', 'b1 the gate built the program',
    'b2 every form loads, the field and FocusControl bound', 'c1 refused: exit 2', 'c2 [name-in-string] at the FindComponent literal',
    'c3 the comment is not a refusal (one occurrence only)', 'c4 nothing written', 'd1 [dfm-name-unbound] in the host form',
    'd2 the message names the embedded frame');
begin
  Result:= '';
  for var N: string in NAMES do
    if N.StartsWith(pCode + ' ') then
      Exit(N);
  raise ET4e9.Create('unknown check code ' + pCode);
end;

function Ids: TArray<string>;
begin
  Result:= [];
  for var K: string in ['a1', 'a2', 'a3', 'a4', 'a5', 'a6', 'a7', 'a8', 'a9', 'a10', 'a11', 'a12', 'b1', 'b2', 'c1', 'c2', 'c3', 'c4',
    'd1', 'd2'] do
    Result:= Result + [CId(K)];
end;

function NewCase(pFx: TT4e9Fx; const pTag: string): TDrCase;  // dl:ok parameter-type-too-wide@1eb8 -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  pFx.CopyFixture(FIXTURE + '\frdemo', pTag);
  Result.Dir:= pFx.P(pTag);
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  Result.Proj:= TPath.Combine(Result.Dir, 'FrDemo.dproj');
end;

procedure IndexCase(pFx: TT4e9Fx; const pC: TDrCase; const pTag: string);
begin
  var R: TC4Res:= pFx.IndexProj(pC.Proj, pC.Db, ['--library-db', 'none']);
  if R.Code <> 0 then
    raise ET4e9.CreateFmt('index %s exit %d', [pTag, R.Code]);
end;

function Rename(pFx: TT4e9Fx; const pC: TDrCase; const pLib, pQName, pTo: string; const pMode: array of string; pGated: Boolean): TDLProcResult;  // dl:ok parameter-type-too-wide@26eb -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  var A: TArray<string>:= ['rename', '--kind', 'symbol', '--name', pQName, '--to', pTo, '--db', pC.Db, '--library-db', pLib];
  for var X: string in pMode do
    A:= A + [X];
  Result:= (if pGated then TT4eDcc.GatedRun(TDLPaths.EngineExe, A, pFx.Work) else TDLProcess.Run(TDLPaths.EngineExe, A, pFx.Work));
end;

function Txt(const pC: TDrCase; const pName: string): string;
begin
  Result:= TFile.ReadAllText(TPath.Combine(pC.Dir, pName));
end;

function Hashes(const pC: TDrCase): string;
begin
  var Files: TArray<string>:= [];
  for var F: string in TDirectory.GetFiles(pC.Dir, '*', TSearchOption.soAllDirectories) do  // dl:ok duplicate-code@3cf8 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
    if C4Rx(TPath.GetExtension(F), '^\.(pas|dfm)$') then
      Files:= Files + [F];
  TArray.Sort<string>(Files, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(TPath.GetFileName(pA), TPath.GetFileName(pB));
    end));
  Result:= '';
  for var F: string in Files do
    Result:= Result + TT4e9.Sha1(F) + ',';
end;

procedure TDLT4e9DfmrenFormRenameTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9dfmren');
  try
    try
      var Lib: string:= Fx.P('lib.sqlite');
      TDLProcess.Run(TDLPaths.EngineExe, ['index', TDLPaths.Repo(FIXTURE + '\vclstub'), '--db', Lib, '--library-db', 'none'], Fx.Work);
      var Gate: TArray<string>:= ['--project', '', '--rsvars', T4E_RSVARS, '--build-timeout', BUILD_TIMEOUT_S.ToString, '--build-in-project', '--apply',
        '--no-backup'];

      var A: TDrCase:= NewCase(Fx, 'a');
      IndexCase(Fx, A, 'a');
      Gate[1]:= A.Proj;
      var R: TDLProcResult:= Rename(Fx, A, Lib, BTN_QNAME, 'BtnRun', Gate, True);
      var Main: string:= Txt(A, 'FrMain.pas');
      var Use: string:= Txt(A, 'FrUse.pas');
      FRec.Add(CId('a1'), R.ExitCode = 0, Format('exit %d %s %s', [R.ExitCode, R.StdOut, R.StdErr]));
      FRec.Add(CId('a2'), C4Rx(Main, 'BtnRun: TButton;'), Main);
      FRec.Add(CId('a3'), C4Rx(Main, 'BtnRun\.Caption:= ''poked'''), Main);
      FRec.Add(CId('a4'), C4Rx(Txt(A, 'FrKid.pas'), 'Result:= BtnRun\.Caption'), Txt(A, 'FrKid.pas'));
      FRec.Add(CId('a5'), C4Rx(Use, 'M\.BtnRun\.Name') and C4Rx(Use, 'K\.BtnRun\.Name'), Use);
      FRec.Add(CId('a6'), C4Rx(Txt(A, 'FrMain.dfm'), 'object BtnRun: TButton'), Txt(A, 'FrMain.dfm'));
      FRec.Add(CId('a7'), C4Rx(Txt(A, 'FrMain.dfm'), 'FocusControl = BtnRun'), Txt(A, 'FrMain.dfm'));
      FRec.Add(CId('a8'), C4Rx(Txt(A, 'FrMain.dfm'), 'Caption = ''BtnGo stays'''), Txt(A, 'FrMain.dfm'));
      FRec.Add(CId('a9'), C4Rx(Txt(A, 'FrKid.dfm'), 'inherited BtnRun: TButton'), Txt(A, 'FrKid.dfm'));
      FRec.Add(CId('a10'), not C4Rx(Main + Txt(A, 'FrKid.pas') + Use + Txt(A, 'FrKid.dfm'), '\bBtnGo\b'));
      FRec.Add(CId('a11'), C4Rx(R.StdErr, 'compile gate: build 1 \(before the write\): 0 error'), R.StdErr);
      FRec.Add(CId('a12'), C4Rx(R.StdErr, 'compile gate: build 2 \(after the write\): 0 error'), R.StdErr);

      var Prog: string:= TPath.Combine(A.Dir, 'Win64\Debug\FrDemo.exe');
      FRec.Add(CId('b1'), TFile.Exists(Prog), Prog);
      if TFile.Exists(Prog) then
      begin
        var O: TDLProcResult:= TDLProcess.Run(Prog, [], A.Dir);
        FRec.Add(CId('b2'), (O.ExitCode = 0) and C4Rx(O.Both, 'main=BtnRun focus=BtnRun kid=BtnRun'), O.Both);
      end
      else
        FRec.Add(CId('b2'), False, 'not reached: no program');

      var C: TDrCase:= NewCase(Fx, 'c');
      var UseC: string:= TPath.Combine(C.Dir, 'FrUse.pas');
      TFile.WriteAllText(UseC, TFile.ReadAllText(UseC).Replace('    M.Poke;'#13#10,
        '    M.Poke;'#13#10'    if M.FindComponent(''BtnGo'') = nil then Writeln(''lost''); // ''BtnGo'' in a comment'#13#10), TEncoding.ASCII);
      IndexCase(Fx, C, 'c');
      var Hc: string:= Hashes(C);
      Gate[1]:= C.Proj;
      R:= Rename(Fx, C, Lib, BTN_QNAME, 'BtnRun', Gate, True);
      FRec.Add(CId('c1'), R.ExitCode = 2, Format('exit %d %s', [R.ExitCode, R.StdOut]));
      FRec.Add(CId('c2'), C4Rx(R.StdOut, 'FrUse\.pas:19:\d+: refused \[name-in-string\]'), R.StdOut);
      FRec.Add(CId('c3'), C4Cnt(R.StdOut, 'refused \[name-in-string\]') = 1, R.StdOut);
      FRec.Add(CId('c4'), Hashes(C) = Hc);

      var D: TDrCase:= NewCase(Fx, 'd');
      IndexCase(Fx, D, 'd');
      R:= Rename(Fx, D, Lib, 'FrFrame.TFrmFrame.BtnF', 'BtnFx', ['--plan'], False);
      FRec.Add(CId('d1'), C4Rx(R.StdOut, 'FrMain\.dfm:\d+:\d+: refused \[dfm-name-unbound\]'), R.StdOut);
      FRec.Add(CId('d2'), C4Rx(R.StdOut, 'embedded frame'), R.StdOut);
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9DfmrenFormRenameTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9DfmrenFormRenameTest.TT4e9DfmrenFormRenameCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9DfmrenFormRenameCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9DfmrenFormRenameTest);

end.