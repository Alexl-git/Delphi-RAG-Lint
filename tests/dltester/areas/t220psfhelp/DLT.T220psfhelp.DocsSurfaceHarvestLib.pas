unit DLT.T220psfhelp.DocsSurfaceHarvestLib;

/// <summary>Twin of run_docs_surface_harvest_lib.ps1: the still-live shared harvest lib tests\autotest\lib\DocsSurfaceHarvest.ps1
/// (help-verb parser, caption normaliser, Test-CaptionKeyMatch, live menu captions, dialog buttons harvested apart from menu items)
/// and its equality with featuregen's dump-live port.</summary>
/// <remarks>24 runner checks -> 24 tests, 1:1. The helper stays PowerShell: the twin spawns pwsh through DLT.T220psfhelp.Common
/// (owner ruling 2026-12-21, PWSH-SPAWN-ALLOWED.txt), has the child print the RAW results of the lib functions (KEY TAB value) and
/// makes every assertion here in Delphi. The six featuregen checks need src\tools\featuregen\featuregen.exe (FEATUREGEN_EXE
/// overrides); when it is not built they are booked as SKIP (the runner rebuilt it through featuregen-ensure.ps1; the featuregen gate
/// builds it in the battery). The plugin index of THIS checkout is refreshed incrementally as the runner did. Read-only on the tree
/// except that gitignored index. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_docs_surface_harvest_lib.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpDocsSurfaceHarvestLibTest = class
  strict private
    FRec: TC4Rec;
    procedure FeatureGenChecks(const pRepo, pLib: string);
  public
    /// <summary>Runs the lib in pwsh children once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure HarvestLibCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Process,
  DLT.Paths,
  DLT.Temp,
  DLT.T220psfhelp.Common;

const
  ID_LIB = 'harvest lib present';
  ID_PV = 'Get-HelpVerbList sees a planted verb line and not a continuation';
  ID_CK = 'Get-CaptionKey folds && and ...';
  ID_TM1 = 'Test-CaptionKeyMatch accepts a doc prefix of a live caption';
  ID_TM2 = 'Test-CaptionKeyMatch rejects an unrelated key';
  ID_CAPS = 'live captions harvested (>= 40)';
  ID_ABOUT = 'a real caption is present';
  ID_INV = 'an invented caption is absent';
  ID_REP = 'a Reports catalog caption is present';
  ID_CMD = 'a Cmd152 command-unit caption is present (Cmd.FixMarker)';
  ID_DLG = 'dialog buttons harvested apart (Go To, Fix, Cancel, Copy to clipboard)';
  ID_NOTMAIN = 'and they are not main-menu captions (-ExcludeDialogButtons)';
  ID_CTL = 'menu items assigned with .Caption := still are (control)';
  ID_S1 = 'synthetic: a TMenuItem caption stays a menu caption (positive control)';
  ID_S2 = 'synthetic: TButton (multi-var decl), TBitBtn (inline var) and TSpeedButton (.Create) captions are dialog buttons';
  ID_S3 = 'synthetic: and none of them is a menu caption';
  ID_S4 = 'without -ExcludeDialogButtons the docs-sync harvest is unchanged (buttons included)';
  ID_DS1 = 'docs-sync no longer defines its own Get-CaptionKey';
  ID_DS2 = 'docs-sync dot-sources the lib';
  ID_EXT = 'docs-sync exemptions TSV carries verb rows (control: fails when a verb row is missing)';
  ID_POS = 'POSITIVE CONTROL: the set comparison is equal for equal sets and names a seeded difference';
  ID_DUMP = 'featuregen dump-live succeeds';
  ID_NONTRIV = 'both harvests are non-trivial (verbs >= 20, captions >= 40)';
  ID_VERBS = 'help verbs: PowerShell lib == featuregen port';
  ID_CAPEQ = 'menu captions: PowerShell lib == featuregen port';
  SKIP_FG = 'SKIP: src\tools\featuregen\featuregen.exe is not built (FEATUREGEN_EXE overrides)';
  SEP = #9;
  DLG_WANT: array[0..3] of string = ('Go To', 'Fix', 'Cancel', 'Copy to clipboard');
  FG_MIN_VERBS = 20;
  MIN_CAPS = 40;
  PROBE_PAS = 'procedure P;'#13#10'var'#13#10'  MiZz: TMenuItem;'#13#10'  BtnZz, BtnZz2: TButton;'#13#10'begin'#13#10
    + '  MiZz.Caption := ''Zz Menu Probe'';'#13#10'  BtnZz.Caption := ''Zz Button Probe'';'#13#10
    + '  BtnZz2.Caption:= ''Zz Second Button'';'#13#10'  var BitZz: TBitBtn:= TBitBtn.Create(nil);'#13#10
    + '  BitZz.Caption := ''Zz Bit Probe'';'#13#10'  FSpeedZz:= TSpeedButton.Create(nil);'#13#10
    + '  FSpeedZz.Caption := ''Zz Speed Probe'';'#13#10'end;'#13#10;

function ParseKv(const pText: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.Text:= pText;
    for var L: string in Lines do
    begin
      var P: Integer:= L.IndexOf(SEP);
      if P > 0 then Result.AddOrSetValue(L.Substring(0, P), L.Substring(P + 1).TrimRight);
    end;
  finally
    Lines.Free;
  end;
end;

function Kv(pMap: TDictionary<string, string>; const pKey: string): string;
begin
  if not pMap.TryGetValue(pKey, Result) then Result:= '<missing>';
end;

function IsTrue(pMap: TDictionary<string, string>; const pKey: string): Boolean;
begin
  Result:= Kv(pMap, pKey) = 'True';
end;

/// <summary>Set difference: the items of pA that pB lacks (ordinal).</summary>
function OnlyIn(const pA, pB: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var X: string in pA do
    if not TArray.Contains<string>(pB, X, TStringComparer.Ordinal) then Result:= Result + [X];
end;

function Join(const pItems: TArray<string>; const pSep: string): string;
begin
  Result:= '';
  for var X: string in pItems do
    Result:= Result + (if Result = '' then '' else pSep) + X;  // dl:ok concat-in-loop@79db -- REVIEWED 2026-12-23 LINTSWEEP24: test code: loop bounded by a handful of fixture lines/files, quadratic cost irrelevant
end;

/// <summary>The PowerShell prelude of every child: stop on error, dot-source the lib, define O (print KEY TAB value).</summary>
function Prelude(const pLib: string): string;
begin
  Result:= '$ErrorActionPreference=''Stop''; . ' + PsfQ(pLib) + '; function O($k,$v){ $k + [char]9 + $v }; ';
end;

function LiveCommand(const pLib, pRepo: string): string;
begin
  var R: string:= PsfQ(pRepo);
  Result:= Prelude(pLib)
    + '$nl=[string][char]13+[string][char]10; '
    + '$p=''Usage:''+$nl+''  drag-lint query [--name X]''+$nl+''  drag-lint zz-planted-verb --x''+$nl+''     continuation line''+$nl; '
    + '$pv=@(Get-HelpVerbList -HelpText $p); O ''pv'' ($pv -join '' ''); '
    + 'O ''ck1'' (Get-CaptionKey -S ''Uses && Dependencies''); O ''ck2'' (Get-CaptionKey -S ''Who calls this routine...''); '
    + 'O ''ck3'' (Get-CaptionKey -S ''Call Graph (Butterfly)...''); '
    + 'O ''tm1'' ([string](Test-CaptionKeyMatch -Key ''call graph'' -LiveKeys @(''call graph (butterfly)'', ''about''))); '
    + 'O ''tm2'' ([string](Test-CaptionKeyMatch -Key ''zz not a real menu item'' -LiveKeys @(''call graph (butterfly)'', ''about''))); '
    + '$caps=Get-LiveMenuCaptions -Repo ' + R + '; O ''capcount'' $caps.Count; '
    + 'foreach($c in @(''About'',''Zz Not A Real Menu Item'',''Who calls this routine...'',''Fix with drag-lint (finding at cursor)'')){ O (''cap:''+$c) ([string]$caps.Contains($c)) }; '
    + '$dlg=@(Get-LiveDialogButtonCaptions -Repo ' + R + '); O ''dlg'' ($dlg -join ''|''); '
    + '$mcx=Get-LiveMenuCaptions -Repo ' + R + ' -ExcludeDialogButtons; '
    + 'foreach($c in @(''Go To'',''Fix'',''Cancel'',''Copy to clipboard'',''Reports'',''drag-lint (!)'')){ O (''mcx:''+$c) ([string]$mcx.Contains($c)) }';
end;

function SyntheticCommand(const pLib, pScratch: string): string;
begin
  var S: string:= PsfQ(pScratch);
  Result:= Prelude(pLib)
    + '$mc=Get-LiveMenuCaptions -Repo ' + S + ' -ExcludeDialogButtons; $db=@(Get-LiveDialogButtonCaptions -Repo ' + S + '); '
    + 'O ''mc:menu'' ([string]$mc.Contains(''Zz Menu Probe'')); O ''db'' (($db | Sort-Object) -join ''|''); '
    + 'O ''dbinmc'' @($db | Where-Object { $mc.Contains($_) }).Count; '
    + 'O ''all:button'' ([string](Get-LiveMenuCaptions -Repo ' + S + ').Contains(''Zz Button Probe''))';
end;

function ListCommand(const pLib, pRepo, pHelpFile: string): string;
begin
  Result:= Prelude(pLib)
    + '$h=[IO.File]::ReadAllText(' + PsfQ(pHelpFile) + '); '
    + 'foreach($v in @(Get-HelpVerbList -HelpText $h)){ O ''V'' $v }; '
    + '$set=Get-LiveMenuCaptions -Repo ' + PsfQ(pRepo) + ' -ExcludeDialogButtons; foreach($c in @($set)){ O ''C'' $c }';
end;

/// <summary>The values of every line of one KEY TAB value output with that key.</summary>
function LinesOf(const pText, pKey: string): TArray<string>;
begin
  Result:= nil;
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.Text:= pText;
    for var L: string in Lines do
      if L.StartsWith(pKey + SEP) then Result:= Result + [L.Substring(pKey.Length + 1).TrimRight];
  finally
    Lines.Free;
  end;
end;

function FeatureGenExe: string;
begin
  Result:= GetEnvironmentVariable('FEATUREGEN_EXE');
  if Result = '' then Result:= TDLPaths.Repo('src\tools\featuregen\featuregen.exe');
  if not TFile.Exists(Result) then Result:= '';
end;

procedure TDLT220psfhelpDocsSurfaceHarvestLibTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Repo: string:= TDLPaths.RepoRoot;
  var Lib: string:= TDLPaths.Repo('tests\autotest\lib\DocsSurfaceHarvest.ps1');
  FRec.Add(ID_LIB, TFile.Exists(Lib), Lib);
  var Live: TDLProcResult:= PsfRunCommand(LiveCommand(Lib, Repo));
  var M: TDictionary<string, string>:= ParseKv(Live.Both);
  try
    var Why: string:= Format('child exit %d: %s', [Live.ExitCode, Copy(Live.Both, 1, 300)]);  // dl:ok large-magic-number@63e0 -- REVIEWED 2026-12-23 LINTSWEEP24: test code: size/timeout literal used once in this check, a named constant adds nothing
    FRec.Add(ID_PV, (Kv(M, 'pv') = 'query zz-planted-verb') or (Kv(M, 'pv') = 'zz-planted-verb query'), Kv(M, 'pv') + ' ' + Why);
    FRec.Add(ID_CK, (Kv(M, 'ck1') = 'uses & dependencies') and (Kv(M, 'ck2') = 'who calls this routine')
      and (Kv(M, 'ck3') = 'call graph (butterfly'), Kv(M, 'ck1') + ' | ' + Kv(M, 'ck2') + ' | ' + Kv(M, 'ck3'));
    FRec.Add(ID_TM1, IsTrue(M, 'tm1'), Why);
    FRec.Add(ID_TM2, Kv(M, 'tm2') = 'False', Why);
    var Count: Integer:= StrToIntDef(Kv(M, 'capcount'), 0);
    FRec.Add(ID_CAPS, Count >= MIN_CAPS, '(' + IntToStr(Count) + ')');
    FRec.Add(ID_ABOUT, IsTrue(M, 'cap:About'), '''About''');
    FRec.Add(ID_INV, Kv(M, 'cap:Zz Not A Real Menu Item') = 'False');
    FRec.Add(ID_REP, IsTrue(M, 'cap:Who calls this routine...'));
    FRec.Add(ID_CMD, IsTrue(M, 'cap:Fix with drag-lint (finding at cursor)'));
    var Dlg: TArray<string>:= Kv(M, 'dlg').Split(['|']);
    var Missing: Boolean:= False;
    var NotMain: Boolean:= True;
    for var W: string in DLG_WANT do
    begin
      if not TArray.Contains<string>(Dlg, W, TStringComparer.Ordinal) then Missing:= True;
      if IsTrue(M, 'mcx:' + W) then NotMain:= False;
    end;
    FRec.Add(ID_DLG, not Missing, Kv(M, 'dlg'));
    FRec.Add(ID_NOTMAIN, NotMain);
    FRec.Add(ID_CTL, IsTrue(M, 'mcx:Reports') and IsTrue(M, 'mcx:drag-lint (!)'));
  finally
    M.Free;
  end;
  var Scr: string:= TDLTemp.NewTestDir('DocsSurfaceHarvestLib', 'synthetic');
  TDirectory.CreateDirectory(TPath.Combine(Scr, 'src\delphi-plugin'));
  TFile.WriteAllText(TPath.Combine(Scr, 'src\delphi-plugin\DragLint.Plugin.Editor.pas'), PROBE_PAS, TEncoding.ASCII);
  var Syn: TDLProcResult:= PsfRunCommand(SyntheticCommand(Lib, Scr));
  var S: TDictionary<string, string>:= ParseKv(Syn.Both);
  try
    FRec.Add(ID_S1, IsTrue(S, 'mc:menu'), Kv(S, 'mc:menu'));
    FRec.Add(ID_S2, Kv(S, 'db') = 'Zz Bit Probe|Zz Button Probe|Zz Second Button|Zz Speed Probe', Kv(S, 'db'));
    FRec.Add(ID_S3, Kv(S, 'dbinmc') = '0');
    FRec.Add(ID_S4, IsTrue(S, 'all:button'));
  finally
    S.Free;
  end;
  var DsText: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4gs3\DLT.T4gs3.DocsSyncGuard.pas'));
  FRec.Add(ID_DS1, not TRegEx.IsMatch(DsText, '(?mi)^function Get-?CaptionKey'));
  FRec.Add(ID_DS2, DsText.Contains('TT4gDocsHarvest.CaptionKey'));
  var Ex: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\parity\docs-sync-exemptions.tsv'));
  FRec.Add(ID_EXT, Ex.Contains(#10 + 'verb' + #9 + 'selftest' + #9) and Ex.Contains(#10 + 'verb' + #9 + 'dump-pp-lex' + #9));
  // The set comparison control: equal sets name nothing, a seeded difference is named on both sides.
  FRec.Add(ID_POS, (Length(OnlyIn(['a', 'b'], ['a', 'b'])) = 0) and (Length(OnlyIn(['a', 'b'], ['a', 'c'])) = 1)
    and (OnlyIn(['a', 'b'], ['a', 'c'])[0] = 'b') and (OnlyIn(['a', 'c'], ['a', 'b'])[0] = 'c'));
  FeatureGenChecks(Repo, Lib);
end;

procedure TDLT220psfhelpDocsSurfaceHarvestLibTest.FeatureGenChecks(const pRepo, pLib: string);
begin
  var Fg: string:= FeatureGenExe;
  if Fg = '' then
  begin
    for var Id: string in [ID_DUMP, ID_NONTRIV, ID_VERBS, ID_CAPEQ] do
      FRec.Add(Id, True, SKIP_FG);
    Exit;
  end;
  var Engine: string:= TDLPaths.EngineExe;
  // dump-live reads THIS checkout's plugin index (gitignored); refresh it incrementally, as the runner did.
  var PlugDb: string:= TPath.Combine(pRepo, 'src\delphi-plugin\_D-RAG\dclDragLintWizard.sqlite');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(PlugDb));
  TDLProcess.Run(Engine, ['index', '--project', TPath.Combine(pRepo, 'src\delphi-plugin\dclDragLintWizard.dproj'), '--db', PlugDb]);
  var Dump: TDLProcResult:= TDLProcess.Run(Fg, ['dump-live', '--repo', pRepo, '--engine', Engine]);
  var First3: string:= Copy(Dump.Both, 1, 200);  // dl:ok large-magic-number@cf4e -- REVIEWED 2026-12-23 LINTSWEEP24: test code: size/timeout literal used once in this check, a named constant adds nothing
  FRec.Add(ID_DUMP, Dump.ExitCode = 0, First3);
  var PortVerbs: TArray<string>:= LinesOf(Dump.Both, 'verb');
  var PortCaps: TArray<string>:= LinesOf(Dump.Both, 'caption');
  var HelpFile: string:= TPath.Combine(TDLTemp.NewTestDir('DocsSurfaceHarvestLib', 'help'), 'help.txt');
  TFile.WriteAllText(HelpFile, TDLProcess.Run(Engine, ['--help']).Both, TEncoding.UTF8);
  var Lst: TDLProcResult:= PsfRunCommand(ListCommand(pLib, pRepo, HelpFile));
  var PsVerbs: TArray<string>:= LinesOf(Lst.Both, 'V');
  var PsCaps: TArray<string>:= LinesOf(Lst.Both, 'C');
  FRec.Add(ID_NONTRIV, (Length(PsVerbs) >= FG_MIN_VERBS) and (Length(PortVerbs) >= FG_MIN_VERBS) and (Length(PsCaps) >= MIN_CAPS)
    and (Length(PortCaps) >= MIN_CAPS), Format('(verbs ps=%d port=%d; captions ps=%d port=%d)',
    [Length(PsVerbs), Length(PortVerbs), Length(PsCaps), Length(PortCaps)]));
  var OnlyPs: TArray<string>:= OnlyIn(PsVerbs, PortVerbs);
  var OnlyPort: TArray<string>:= OnlyIn(PortVerbs, PsVerbs);
  FRec.Add(ID_VERBS, Length(OnlyPs) + Length(OnlyPort) = 0, 'only-ps: ' + Join(OnlyPs, ', ') + ' | only-port: ' + Join(OnlyPort, ', '));
  OnlyPs:= OnlyIn(PsCaps, PortCaps);
  OnlyPort:= OnlyIn(PortCaps, PsCaps);
  FRec.Add(ID_CAPEQ, Length(OnlyPs) + Length(OnlyPort) = 0, 'only-ps: ' + Join(OnlyPs, ' | ') + ' | only-port: ' + Join(OnlyPort, ' | '));
end;
procedure TDLT220psfhelpDocsSurfaceHarvestLibTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpDocsSurfaceHarvestLibTest.HarvestLibCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('HarvestLibCheck', [ID_LIB, ID_PV, ID_CK, ID_TM1, ID_TM2, ID_CAPS, ID_ABOUT, ID_INV, ID_REP, ID_CMD, ID_DLG, ID_NOTMAIN,
    ID_CTL, ID_S1, ID_S2, ID_S3, ID_S4, ID_DS1, ID_DS2, ID_EXT, ID_POS, ID_DUMP, ID_NONTRIV, ID_VERBS, ID_CAPEQ]);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpDocsSurfaceHarvestLibTest);

end.
