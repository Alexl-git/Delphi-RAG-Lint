unit DLT.T4e7.CyclefixR1Dcc;

/// <summary>Twin of run_cyclefix_r1_dcc.ps1: a routine-call inversion (R1) plan of `cycles --plan`, followed by
/// tools\follow-cycle-plan.ps1, compiles and the program prints byte-for-byte what the untouched build printed, for
/// circular-demo and the cyclefix trees r1extend, r1stdcall, r1create (r1extend without its leaf), r1two, r1mixed and
/// sigincycleenum; positive control: the followed demo without the initialization assignment prints something else.</summary>
/// <remarks>FIXDCC: every msbuild runs through TT4e7.GatedBat (gated) with the runner's line in a TT4e7Fx scratch copy; index and
/// `cycles --plan` run on the process route (scratch DBs, stdout only); the follower is the repo's own script in a spawned
/// pwsh. Program output is compared as decoded text (the runner compares base64 of the bytes). rsvars.bat missing -> the
/// runner's SKIP text for every id. 7 trees x 5 checks + 3 positive-control checks: 38 checks -> 38 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_r1_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixR1DccTest = class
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
    procedure TT4e7CyclefixR1DccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common;

type
  /// <summary>Invoke-Build's result.</summary>
  TR1Build = record
    Ok: Boolean;
    Errors: string;
  end;

  /// <summary>One tree of the runner.</summary>
  TR1Tree = record
    Tag, Src, Dproj: string;
    Cycle: Integer;
    DropLeaf: Boolean;
  end;

const
  NO_EXE = '<no exe>';
  CRLF = #13#10;
  FX_ROOT = 'tests\fixtures\cyclefix\';
  TREES: array[0..6] of TR1Tree = (
    (Tag: 'demo'; Src: 'circular-demo'; Dproj: 'CircularDemo.dproj'; Cycle: 3; DropLeaf: False),
    (Tag: 'r1extend'; Src: FX_ROOT + 'r1extend'; Dproj: 'R1Extend.dproj'; Cycle: 1; DropLeaf: False),
    (Tag: 'r1stdcall'; Src: FX_ROOT + 'r1stdcall'; Dproj: 'R1Extend.dproj'; Cycle: 1; DropLeaf: False),
    (Tag: 'r1create'; Src: FX_ROOT + 'r1extend'; Dproj: 'R1Extend.dproj'; Cycle: 1; DropLeaf: True),
    (Tag: 'r1two'; Src: FX_ROOT + 'r1two'; Dproj: 'R1Extend.dproj'; Cycle: 1; DropLeaf: False),
    (Tag: 'r1mixed'; Src: FX_ROOT + 'r1mixed'; Dproj: 'R1Extend.dproj'; Cycle: 1; DropLeaf: False),
    (Tag: 'sigincycleenum'; Src: FX_ROOT + 'sigincycleenum'; Dproj: 'R1Extend.dproj'; Cycle: 1; DropLeaf: False));
  C_PC0 = 'pc0 the assignment line was removed';
  C_PC1 = 'pc1 it still compiles';
  C_PC2 = 'pc2 its stdout DIFFERS from the untouched build (the compare has teeth)';

function TreeIds(const pTag: string; pCycle: Integer): TArray<string>;
begin
  Result:= [pTag + ' 0 the untouched copy builds', pTag + ' 1 planned (exit 0)',
    pTag + ' 2 the follower applies cycle ' + pCycle.ToString + ' (exit 0)',
    pTag + ' 3 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)',
    pTag + ' 4 its stdout is byte-identical to the untouched build''s'];
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var T: TR1Tree in TREES do
    Result:= Result + TreeIds(T.Tag, T.Cycle);
  Result:= Result + [C_PC0, C_PC1, C_PC2];
end;

procedure CopyTree(const pFrom, pTo: string);  // dl:ok duplicate-code@a03f -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
  begin
    var Ext: string:= TPath.GetExtension(F);
    if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  end;
end;

/// <summary>Set-Text: CRLF line ends, ASCII.</summary>
procedure SetText(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, TRegEx.Replace(pText, '\r?\n', CRLF), TEncoding.ASCII);
end;

/// <summary>$dropLeaf: R1Title.Untangle removed from the tree, the .dpr and the .dproj.</summary>
procedure DropLeaf(const pDir: string);
begin
  TFile.Delete(TPath.Combine(pDir, 'R1Title.Untangle.pas'));
  var Dpr: string:= TPath.Combine(pDir, 'R1Extend.dpr');
  SetText(Dpr, TFile.ReadAllText(Dpr).Replace('  R1Title.Untangle in ''R1Title.Untangle.pas'',' + CRLF, '').Replace(
    '    Writeln(''[main] style '', Ord(tsBold));' + CRLF, ''));
  var Dpj: string:= TPath.Combine(pDir, 'R1Extend.dproj');
  SetText(Dpj, TFile.ReadAllText(Dpj).Replace('        <DCCReference Include="R1Title.Untangle.pas"/>' + CRLF, ''));
end;

/// <summary>Invoke-Build: gated msbuild (Win64 Debug); ok = BUILD_EXITCODE=0 and no error E / fatal F line.</summary>
function InvokeBuild(const pWork, pDproj: string): TR1Build;
begin
  var R: TDLProcResult:= TT4e7.GatedBat(pWork, 'build-' + TPath.GetFileName(TPath.GetDirectoryName(pDproj)) + '.bat',
    ['cd /d "' + TPath.GetDirectoryName(pDproj) + '"', 'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' +
    pDproj + '"']);
  var Text: string:= R.Both.Replace(CRLF, #10);  // dl:ok duplicate-code@5baa -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var Errs: TStringList:= TStringList.Create;
  try
    for var M: TMatch in TRegEx.Matches(Text, '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$') do
      if Errs.IndexOf(M.Value.Trim) < 0 then
        Errs.Add(M.Value.Trim);
    Result.Ok:= C4Rx(Text, 'BUILD_EXITCODE=0') and (Errs.Count = 0);
    Result.Errors:= string.Join(' | ', Errs.ToStringArray);
  finally
    Errs.Free;
  end;
end;

/// <summary>Invoke-Program: the stdout of the built exe run in its own folder, or NO_EXE.</summary>
function InvokeProgram(const pDproj: string): string;
begin
  var Exe: string:= TPath.Combine(TPath.GetDirectoryName(pDproj), 'Win64\Debug\' + TPath.GetFileNameWithoutExtension(pDproj) +
    '.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

/// <summary>Test-Tree: untouched build + stdout, then plan / follow / build / run on a second copy.</summary>
function TestTree(pRec: TC4Rec; pFx: TT4e7Fx; const pT: TR1Tree; out pOut0: string): string;
begin
  var Id: TArray<string>:= TreeIds(pT.Tag, pT.Cycle);
  var Base: string:= pFx.P(pT.Tag + '-base');
  Result:= pFx.P(pT.Tag + '-edit');
  CopyTree(TDLPaths.Repo(pT.Src), Base);
  CopyTree(TDLPaths.Repo(pT.Src), Result);
  if pT.DropLeaf then
  begin
    DropLeaf(Base);
    DropLeaf(Result);
  end;
  var B0: TR1Build:= InvokeBuild(pFx.Work, TPath.Combine(Base, pT.Dproj));
  pRec.Add(Id[0], B0.Ok, B0.Errors);
  pOut0:= InvokeProgram(TPath.Combine(Base, pT.Dproj));
  var Db: string:= pFx.P(pT.Tag + '.sqlite');
  pFx.IndexProj(TPath.Combine(Result, pT.Dproj), Db, []);
  pFx.OutOnly:= True;
  var Plan: TC4Res:= pFx.Run(['cycles', '--db', Db, '--plan', '--library-db', 'none']);
  pFx.OutOnly:= False;
  var PlanFile: string:= pFx.P('plan-' + pT.Tag + '.out');
  TFile.WriteAllText(PlanFile, Plan.Out);
  pRec.Add(Id[1], Plan.Code = 0, 'exit=' + Plan.Code.ToString);
  var Fo: TDLProcResult:= TT4e7.Follow(PlanFile, pT.Cycle, Result, pFx.Work);
  pRec.Add(Id[2], Fo.ExitCode = 0, TT4e7.OneLine(Fo.Both));
  var B1: TR1Build:= InvokeBuild(pFx.Work, TPath.Combine(Result, pT.Dproj));
  pRec.Add(Id[3], B1.Ok, B1.Errors);
  var Out1: string:= InvokeProgram(TPath.Combine(Result, pT.Dproj));
  pRec.Add(Id[4], (pOut0 <> NO_EXE) and (Out1 = pOut0), 'before=[' + pOut0 + '] after=[' + Out1 + ']');
end;

procedure TDLT4e7CyclefixR1DccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7r1dcc');
  try
    try
      var DemoEdit, DemoOut0, Ignored: string;
      for var T: TR1Tree in TREES do
        if T.Tag = 'demo' then
          DemoEdit:= TestTree(FRec, Fx, T, DemoOut0)
        else
          TestTree(FRec, Fx, T, Ignored);
      var Vm: string:= TPath.Combine(DemoEdit, 'DemoBlueprint.ViewModel.pas');
      var Tx: string:= TFile.ReadAllText(Vm);
      SetText(Vm, Tx.Replace('  DemoBlueprintViewModelCreatePtr := DemoBlueprintViewModelCreate;' + CRLF, ''));
      FRec.Add(C_PC0, TFile.ReadAllText(Vm) <> Tx);
      var Bc: TR1Build:= InvokeBuild(Fx.Work, TPath.Combine(DemoEdit, 'CircularDemo.dproj'));
      FRec.Add(C_PC1, Bc.Ok, Bc.Errors);
      var OutC: string:= InvokeProgram(TPath.Combine(DemoEdit, 'CircularDemo.dproj'));
      FRec.Add(C_PC2, (OutC <> NO_EXE) and (OutC <> DemoOut0), 'out=[' + OutC + ']');
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7CyclefixR1DccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixR1DccTest.TT4e7CyclefixR1DccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixR1DccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixR1DccTest);

end.
