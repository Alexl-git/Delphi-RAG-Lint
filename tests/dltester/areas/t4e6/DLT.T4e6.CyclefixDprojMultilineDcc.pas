unit DLT.T4e6.CyclefixDprojMultilineDcc;

/// <summary>Twin of run_cyclefix_dproj_multiline_dcc.ps1 (E-DPROJ-LEAF-LINEBREAK, wave 147): a form or data module listed in
/// the .dproj with children (`DCCReference ... Form ... /DCCReference`) must not make `cycles --fix --apply` write the line
/// for a NEW unit inside that element. Two writers: lf (RegisterLeaves: a created leaf next to its multi-line unit, the
/// cycle-lab ctor tree) and rd (RegisterDeclUnit A2: the declaring unit R1Title joins the program after the LAST, multi-line
/// DCCReference of r1extend). Each: untouched copy built and run; `--fix --apply` (real dcc gate) exit 0; the applied .dproj
/// parses as XML; the new unit is a self-closing DCCReference AFTER the element; the applied copy builds; stdout identical.
/// Positive control pc: the old shape (the opening line copied right after itself) does not parse as XML.</summary>
/// <remarks>FIXDCC: every msbuild goes through TT4e6.GatedBat (one TT4eDcc slot, the runner's own bat lines) and every
/// `cycles --fix --apply` through TT4eDcc.GatedRun on TDLPaths.EngineExe (the runner defaults to third_party\dll-win64 first;
/// the twin always uses the private engine). The platform library is the shared read-only library-Win64-D13.sqlite (the runner
/// copies it first only to keep its run folder self-contained). 16 checks (pc 2, lf 7, rd 7) -> 16 tests, ids in the runner's
/// order. SKIP (no rsvars.bat, or no library DB) passes every id with the runner's SKIP text; an exception fails the
/// remaining ids as "not reached". Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_dproj_multiline_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixDprojMultilineDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once (gated builds) and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixDprojMultilineDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  Xml.XMLIntf,
  Xml.XMLDoc,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e6.Common;

const
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  BUILD_TIMEOUT = '600';
  LAB = 'docs\examples\cycle-lab';
  FX_R1 = 'tests\fixtures\cyclefix\r1extend';
  CTOR_GUID = '{8E2A4C61-3F7B-4D95-A0C8-1B6E9D3F5A27}';
  R1_GUID = '{5A1C7E94-2B6D-4F03-8C9A-7E3B1D0F2A85}';
  ERR_RX = '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$';
  NO_EXE = '<no exe>';
  CRLF = #13#10;
  DPR_CTOR = 'program CtorLab;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  System.SysUtils,'#13#10 +
    '  LabCtorOwner in ''LabCtorOwner.pas'','#13#10'  LabCtorChild in ''LabCtorChild.pas'';'#13#10'var'#13#10 +
    '  O: TLabCtorOwner;'#13#10'begin'#13#10'  try'#13#10'    O := TLabCtorOwner.Create;'#13#10'    try'#13#10 +
    '      O.Poke;'#13#10'    finally'#13#10'      O.Free;'#13#10'    end;'#13#10'  except'#13#10 +
    '    on E: Exception do Writeln(''died: '', E.ClassName);'#13#10'  end;'#13#10'end.';

type
  /// <summary>Raised on a twin defect (fixture edit not applied, checks out of order).</summary>
  EMlTwin = class(Exception);

  /// <summary>One case of the runner's $Cases table.</summary>
  TMlCase = record
    Tag: string;
    Dproj: string;
    Anchor: string;
    Added: string;
  end;

  /// <summary>The runner's script, recording into a TC4Rec. The caller owns the recorder and the scratch fixture.</summary>
  TMlRun = class  // dl:ok high-response@93e1 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  strict private
    FRec: TC4Rec;
    FFx: TT4e6Fx;
    FIds: TArray<string>;
    FLib: string;
    procedure Check(const pKey: string; pOk: Boolean; const pDetail: string = '');
    class procedure NewLf(const pDir: string); static;
    class procedure NewRd(const pDir: string); static;
    procedure NewCase(const pTag, pDir: string);
    function Build(const pDproj: string; out pErrors: string): Boolean;
    class function ProgOut(const pDproj: string): string; static;
    procedure Case1(const pCase: TMlCase);
  public
    constructor Create(pRec: TC4Rec; pFx: TT4e6Fx; const pIds: TArray<string>);
    procedure Run;
  end;

function ApplyIds(const pTag: string): TArray<string>;
begin
  Result:= [pTag + '0 the untouched copy builds', pTag + '1 the plan wrote something (not refused before the gate)',
    pTag + '2 --fix --apply passes the dcc gate (exit 0)', pTag + '3 the applied .dproj parses as XML',
    pTag + '4 the new unit is self-closing, after the element', pTag + '5 the applied copy builds',
    pTag + '6 stdout byte-identical to the untouched build''s'];
end;

function Ids: TArray<string>;
begin
  Result:= ['pc0 the multi-line fixture .dproj parses', 'pc1 the opening line copied inside the element does NOT parse'] +
    ApplyIds('lf') + ApplyIds('rd');
end;

function SetText(const pPath, pText: string): Boolean;
begin
  TFile.WriteAllText(pPath, TRegEx.Replace(pText, '\r?\n', CRLF), TEncoding.ASCII);
  Result:= True;
end;

function EditFile(const pPath, pOld, pNew: string): Boolean;
begin
  var T: string:= TFile.ReadAllText(pPath);
  var N: string:= T.Replace(TRegEx.Replace(pOld, '\r?\n', CRLF), TRegEx.Replace(pNew, '\r?\n', CRLF));
  if N = T then
    raise EMlTwin.Create('fixture edit did not apply in ' + pPath + ' : ' + pOld);
  Result:= SetText(pPath, N);
end;

function MultiLine(const pUnit, pForm: string): string;
begin
  Result:= '<DCCReference Include="' + pUnit + '.pas">'#13#10'            <Form>' + pForm + '</Form>'#13#10 +
    '        </DCCReference>';
end;

function NewCaseRec(const pTag, pDproj, pAnchor, pAdded: string): TMlCase;
begin
  Result.Tag:= pTag;
  Result.Dproj:= pDproj;
  Result.Anchor:= pAnchor;
  Result.Added:= pAdded;
end;

function IsXml(const pText: string): Boolean;
begin
  try
    Result:= LoadXMLData(pText) <> nil;
  except
    on Exception do
      Result:= False;
  end;
end;

{ TMlRun }

constructor TMlRun.Create(pRec: TC4Rec; pFx: TT4e6Fx; const pIds: TArray<string>);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= pFx;
  FIds:= pIds;
  FLib:= LIBRARY_DB;
end;

procedure TMlRun.Check(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  var I: Integer:= FRec.Count;
  if (I > High(FIds)) or not FIds[I].StartsWith(pKey + ' ') then
    raise EMlTwin.Create('twin defect: check ' + pKey + ' recorded out of order (next id #' + I.ToString + ')');
  FRec.Add(FIds[I], pOk, pDetail);
end;

class procedure TMlRun.NewLf(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  for var U: string in ['LabCtorOwner', 'LabCtorChild'] do
    TFile.Copy(TDLPaths.Repo(LAB + '\' + U + '.pas'), TPath.Combine(pDir, U + '.pas'), True);
  SetText(TPath.Combine(pDir, 'CtorLab.dpr'), DPR_CTOR);
  var Pj: string:= TFile.ReadAllText(TDLPaths.Repo(FX_R1 + '\R1Extend.dproj'));
  Pj:= Pj.Replace('R1Extend', 'CtorLab').Replace(R1_GUID, CTOR_GUID);
  Pj:= TRegEx.Replace(Pj, '(?m)^\s*<DCCReference Include="[^"]+"/>\r?\n', '');
  Pj:= Pj.Replace('</DelphiCompile>', '</DelphiCompile>'#13#10'        <DCCReference Include="LabCtorOwner.pas"/>'#13#10'        ' +
    MultiLine('LabCtorChild', 'LabChildForm'));
  SetText(TPath.Combine(pDir, 'CtorLab.dproj'), Pj);
end;

class procedure TMlRun.NewRd(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FX_R1)) do
    if MatchText(TPath.GetExtension(F), ['.pas', '.dpr', '.dproj']) then
      TFile.Copy(F, TPath.Combine(pDir, TPath.GetFileName(F)), True);
  EditFile(TPath.Combine(pDir, 'R1Extend.dpr'), '  R1Title in ''R1Title.pas'','#10, '');
  EditFile(TPath.Combine(pDir, 'R1Extend.dproj'), '        <DCCReference Include="R1Title.pas"/>'#10, '');
  EditFile(TPath.Combine(pDir, 'R1Extend.dproj'), '<DCCReference Include="R1Nav.pas"/>', MultiLine('R1Nav', 'R1NavForm'));
end;

procedure TMlRun.NewCase(const pTag, pDir: string);
begin
  if pTag = 'lf' then
    NewLf(pDir)
  else
    NewRd(pDir);
end;

function TMlRun.Build(const pDproj: string; out pErrors: string): Boolean;  // dl:ok duplicate-code@1710 -- REVIEWED 2026-12-18 TESTCONVAH: DUnitX test twin: the msbuild / program-output helpers mirror the same helpers of the sibling runner twin (the twins keep the runner script shape); a shared helper would hide which runner a failure belongs to
begin
  var Dir: string:= TPath.GetDirectoryName(pDproj);
  var R: TDLProcResult:= TT4e6.GatedBat(FFx.P('bat-' + TPath.GetFileName(Dir)), ['cd /d "' + Dir + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + pDproj + '" 2>&1']);
  var Text: string:= R.Both;
  var Errs: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(Text, ERR_RX) do
    begin
      var V: string:= M.Value.Trim;
      if not Errs.Contains(V) then
        Errs.Add(V);
    end;
    pErrors:= string.Join(' | ', Errs.ToArray);
    Result:= C4Rx(Text, 'BUILD_EXITCODE=0') and (Errs.Count = 0);
  finally
    Errs.Free;
  end;
end;

class function TMlRun.ProgOut(const pDproj: string): string;
begin
  var Exe: string:= TPath.Combine(TPath.GetDirectoryName(pDproj), 'Win64\Debug\' + TPath.GetFileNameWithoutExtension(pDproj) + '.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

procedure TMlRun.Case1(const pCase: TMlCase);
begin
  var T: string:= pCase.Tag;
  var Base: string:= FFx.P(T + '-base');
  var Edit: string:= FFx.P(T + '-edit');
  NewCase(T, Base);
  NewCase(T, Edit);
  var Errs: string;
  var Ok: Boolean:= Build(TPath.Combine(Base, pCase.Dproj), Errs);
  Check(T + '0', Ok, Errs);
  var Out0: string:= ProgOut(TPath.Combine(Base, pCase.Dproj));

  var Dproj: string:= TPath.Combine(Edit, pCase.Dproj);
  var Db: string:= FFx.P(T + '-apply.sqlite');
  FFx.Run(['index', '--project', Dproj, '--db', Db, '--library-db', 'none']);
  var Ap: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--apply', '--no-backup', '--build-timeout',
    BUILD_TIMEOUT, '--cycle', '1', '--project', Dproj, '--db', Db, '--library-db', FLib], FFx.Work);
  Check(T + '1', not C4Rx(Ap.StdOut, 'Fix it: not available'));
  Check(T + '2', Ap.ExitCode = 0, 'exit=' + Ap.ExitCode.ToString + ' ' + TT4e6.Tail(Ap.Both.Trim, 3));  // dl:ok magic-literal@5e05 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  var Pj: string:= TFile.ReadAllText(Dproj);
  Check(T + '3', IsXml(Pj));
  Check(T + '4', C4Rx(Pj, '(?s)<DCCReference Include="' + TRegEx.Escape(pCase.Anchor) + '\.pas">.*?</DCCReference>\s*<DCCReference Include="' +
    TRegEx.Escape(pCase.Added) + '"/>'), pCase.Added);
  Ok:= Build(Dproj, Errs);
  Check(T + '5', Ok, Errs);
  var Out1: string:= ProgOut(Dproj);
  Check(T + '6', (Out0 <> NO_EXE) and (Out1 = Out0));
end;

procedure TMlRun.Run;
begin
  var Pc: string:= FFx.P('pc');
  NewLf(Pc);
  var Pj: string:= TFile.ReadAllText(TPath.Combine(Pc, 'CtorLab.dproj'));
  Check('pc0', IsXml(Pj));
  var Old: string:= Pj.Replace('<DCCReference Include="LabCtorChild.pas">',
    '<DCCReference Include="LabCtorChild.pas">'#13#10'        <DCCReference Include="LabCtorChild.Untangle.pas">');
  Check('pc1', (Old <> Pj) and not IsXml(Old));
  Case1(NewCaseRec('lf', 'CtorLab.dproj', 'LabCtorChild', 'LabCtorChild.Untangle.pas'));
  Case1(NewCaseRec('rd', 'R1Extend.dproj', 'R1Nav', 'R1Title.pas'));
end;

{ TDLT4e6CyclefixDprojMultilineDccTest }

procedure TDLT4e6CyclefixDprojMultilineDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  if not TFile.Exists(LIBRARY_DB) then
  begin
    FSkip:= 'SKIP: no platform library DB at ' + LIBRARY_DB;
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6dprojml');
  try
    var Run: TMlRun:= TMlRun.Create(FRec, Fx, Ids);
    try
      try
        Run.Run;
      except
        on E: Exception do
          TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
      end;
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixDprojMultilineDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixDprojMultilineDccTest.TT4e6CyclefixDprojMultilineDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixDprojMultilineDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixDprojMultilineDccTest);

end.
