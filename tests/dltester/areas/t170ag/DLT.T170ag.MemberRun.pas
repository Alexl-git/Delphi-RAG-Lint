unit DLT.T170ag.MemberRun;

/// <summary>The Test-Tree / positive control / z1 script shared by the member hand-over twins (run_cyclefix_c1_guarded_dcc.ps1 and
/// run_cyclefix_c7_typecast_dcc.ps1): trees are copies of tests/fixtures/cyclefix/memberwrite without its `with`-body write plus one
/// edit, built, planned, followed with tools/follow-cycle-plan.ps1, built again and compared byte for byte.</summary>
/// <remarks>Every msbuild goes through the dcc gate (TAgDcc.Build); the follower is the native port DLT.T170ag.Follow (2.2 PSF22C2; no pwsh child); the platform
/// library DB (or the copy DLTESTER_AG_LIBRARY_DB names) is passed read only and the real ones' stamps compared (z1). Not thread-safe; the caller owns the recorder.</remarks>

interface

uses
  DLT.T2c4.Common;

const
  /// <summary>Consumer guard of OnData (Sender).</summary>
  MR_ON_DATA = '  if not (Sender is TDemoGagePort) then'#10'    Exit;'#10;
  /// <summary>Consumer guard of Attach (Owner).</summary>
  MR_ATTACH = '  if not (Owner is TDemoGagePort) then'#10'    Exit;'#10;
  /// <summary>Consumer guard of Attach followed by the `with` of the fixture.</summary>
  MR_ATTACH_WITH = '  if not (Owner is TDemoGagePort) then'#10'    Exit;'#10'  with Owner as TDemoGagePort do'#10;

type
  /// <summary>One tree: the edit (Old to New) and the rewritten text the followed consumer must carry.</summary>
  TMemberSpec = record
    Tag: string;
    Old: string;
    New: string;
    Rewritten: string;
  end;

/// <summary>Builds a tree spec.</summary>
/// <param name="pTag">Tree tag.</param>
/// <param name="pOld">Text of DemoUIConnect.pas to replace.</param>
/// <param name="pNew">Replacement.</param>
/// <param name="pRewritten">Text the followed consumer must contain.</param>
/// <returns>The spec.</returns>
function MemberSpec(const pTag, pOld, pNew, pRewritten: string): TMemberSpec;

/// <summary>The check ids of a run over the given trees, in the runner's order.</summary>
/// <param name="pTags">Tree tags.</param>
/// <returns>The ids.</returns>
function MemberIds(const pTags: array of string): TArray<string>;

/// <summary>The whole script of one runner: s0, the trees, the positive control on tree pPcTree, z1.</summary>
/// <param name="pRec">Recorder.</param>
/// <param name="pSpecs">The trees.</param>
/// <param name="pWhat">Noun of the prep check ("guarded cast").</param>
/// <param name="pPcTree">Index of the tree whose followed copy gets the positive control.</param>
/// <param name="pPcOld">Rewritten line before the control edit.</param>
/// <param name="pPcNew">Rewritten line after the control edit (stdout must differ).</param>
procedure RunMember(pRec: TC4Rec; const pSpecs: array of TMemberSpec; const pWhat: string; pPcTree: Integer;
  const pPcOld, pPcNew: string);

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4e6.Common,
  DLT.T170ag.Common,
  DLT.T170ag.Dcc,
  DLT.T170ag.Follow;

const
  WITH_WRITE = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it'#10;
  PLAN_CUT = 'by **member hand-over through an extracted interface**';

function MemberSpec(const pTag, pOld, pNew, pRewritten: string): TMemberSpec;
begin
  Result.Tag:= pTag;
  Result.Old:= pOld;
  Result.New:= pNew;
  Result.Rewritten:= pRewritten;
end;

function MemberIds(const pTags: array of string): TArray<string>;
begin
  Result:= ['s0'];
  for var T: string in pTags do
    Result:= Result + [T + ' prep.base', T + ' prep.edit', T + ' 0', T + ' 1', T + ' 2', T + ' 3', T + ' 4', T + ' 5'];
  Result:= Result + ['pc0', 'pc1', 'pc2', 'z1'];
end;


{ The --library-db of the plans: DLTESTER_AG_LIBRARY_DB (a COPY, for lanes that must not open the real one) or the platform library. }
function LibDb: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_AG_LIBRARY_DB');
  if Result = '' then Result:= AG_LIBRARY_WIN64;
end;

{ Copies the .pas / .dpr / .dproj files of one fixture folder (not recursive). }
procedure CopyTree(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  end;
end;

/// <summary>Test-Tree: untouched build + stdout, then plan / follow / build / run on a second copy.</summary>
function TestTree(pRec: TC4Rec; pFx: TT4e6Fx; const pSpec: TMemberSpec; const pWhat: string; out pEdit, pOut0: string): Boolean;
begin
  var T: string:= pSpec.Tag;
  var Base: string:= pFx.P(T + '-base');
  pEdit:= pFx.P(T + '-edit');
  var Which: TArray<string>:= ['prep.base', 'prep.edit'];
  var Dirs: TArray<string>:= [Base, pEdit];
  for var K: Integer:= 0 to 1 do
  begin
    CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\memberwrite'), Dirs[K]);
    var U: string:= TPath.Combine(Dirs[K], 'DemoUIConnect.pas');
    var Ok: Boolean:= TAgDcc.EditFile(U, WITH_WRITE, '');
    Ok:= Ok and TAgDcc.EditFile(U, pSpec.Old, pSpec.New);
    pRec.Add(T + ' ' + Which[K], Ok, 'the copy carries the ' + pWhat);
  end;
  var Errs: string;
  pRec.Add(T + ' 0', TAgDcc.Build(pFx, TPath.Combine(Base, 'MemberWrite.dproj'), Errs), Errs);
  pOut0:= TAgDcc.ProgramOut(TPath.Combine(Base, 'MemberWrite.dproj'));
  var Dproj: string:= TPath.Combine(pEdit, 'MemberWrite.dproj');
  var Db: string:= pFx.P(T + '.sqlite');
  pFx.IndexProject(Dproj, Db);
  pFx.OutOnly:= True;
  var Plan: TC4Res:= pFx.Run(['cycles', '--db', Db, '--plan', '--library-db', LibDb]);
  var PlanFile: string:= pFx.P('plan-' + T + '.out');
  TFile.WriteAllBytes(PlanFile, TEncoding.UTF8.GetBytes(Plan.Out));
  pRec.Add(T + ' 1', (Plan.Code = 0) and Plan.Out.Contains(PLAN_CUT) and not Plan.Out.Contains('refused: '), 'exit=' + IntToStr(Plan.Code));
  var FoOut: string;
  var FoExit: Integer:= TCycleFollow.Run(PlanFile, 1, pEdit, False, FoOut);
  FoOut:= FoOut.Replace(#10, ' | ');
  pRec.Add(T + ' 2', FoExit = 0, FoOut);
  var Ui: string:= TFile.ReadAllText(TPath.Combine(pEdit, 'DemoUIConnect.pas'));
  var Code: string:= '';
  var RxLine: TRegEx:= TRegEx.Create('//.*$');
  var RxBrace: TRegEx:= TRegEx.Create('\{[^}]*\}');
  for var L: string in TAg.Lf(Ui).Split([#10]) do
    Code:= Code + RxBrace.Replace(RxLine.Replace(L, ''), '') + #10;
  pRec.Add(T + ' 3', Ui.Contains(pSpec.Rewritten) and not TAg.Rx(Code, '\bTDemoGagePort\b'), 'the consumer carries the rewritten cast');
  pRec.Add(T + ' 4', TAgDcc.Build(pFx, Dproj, Errs), Errs);
  var Out1: string:= TAgDcc.ProgramOut(Dproj);
  pRec.Add(T + ' 5', (pOut0 <> AG_NO_EXE) and (Out1 = pOut0), 'stdout of the followed build differs from the untouched build');
  Result:= True;
end;

/// <summary>The whole script of one runner: s0, the trees, the positive control on the pc tree, z1.</summary>
procedure RunMember(pRec: TC4Rec; const pSpecs: array of TMemberSpec; const pWhat: string; pPcTree: Integer;
  const pPcOld, pPcNew: string);
begin
  var Stamp0: string:= TAg.LibStamp;
  pRec.Add('s0', TFile.Exists(LibDb), LibDb);
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170agmember');
  try
    var Edits: TArray<string>;
    var Outs: TArray<string>;
    SetLength(Edits, Length(pSpecs));
    SetLength(Outs, Length(pSpecs));
    for var K: Integer:= 0 to High(pSpecs) do
      TestTree(pRec, Fx, pSpecs[K], pWhat, Edits[K], Outs[K]);
    var U: string:= TPath.Combine(Edits[pPcTree], 'DemoUIConnect.pas');
    pRec.Add('pc0', TAgDcc.EditFile(U, pPcOld, pPcNew), 'the rewritten line was changed');
    var Errs: string;
    pRec.Add('pc1', TAgDcc.Build(Fx, TPath.Combine(Edits[pPcTree], 'MemberWrite.dproj'), Errs), Errs);
    var OutC: string:= TAgDcc.ProgramOut(TPath.Combine(Edits[pPcTree], 'MemberWrite.dproj'));
    pRec.Add('pc2', (OutC <> AG_NO_EXE) and (OutC <> Outs[pPcTree]), 'stdout must DIFFER from the untouched build (the compare has teeth)');
  finally
    Fx.Free;
  end;
  var Stamp1: string:= TAg.LibStamp;
  pRec.Add('z1', Stamp0 = Stamp1, 'before [' + Stamp0 + '] after [' + Stamp1 + ']');
end;

end.
