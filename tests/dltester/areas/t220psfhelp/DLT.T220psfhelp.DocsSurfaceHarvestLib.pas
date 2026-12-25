unit DLT.T220psfhelp.DocsSurfaceHarvestLib;

/// <summary>What the docs guards read from the tree: the verb list of --help, caption keys, the live menu captions, dialog buttons harvested apart from menu items; and featuregen's dump-live reads the same.</summary>
/// <remarks>From run_docs_surface_harvest_lib.ps1. The harvest is TT4gDocsHarvest (DLT.T4gs3.DocsHarvest); featuregen has its own (FeatureGen.Live), and the last checks
/// compare the two. They need src\tools\featuregen\featuregen.exe (FEATUREGEN_EXE overrides) and are a SKIP when it is not built. The plugin index of this checkout
/// (gitignored) is refreshed first. Read-only on the tree except that index. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The harvest behind the docs guards.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpDocsSurfaceHarvestLibTest = class
  strict private
    FRec: TC4Rec;
    procedure FeatureGenChecks(const pRepo: string);
  public
    /// <summary>Harvests this tree and a planted one, and records every check.</summary>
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
  DLT.T4gs3.FlagVerbMap,
  DLT.T4gs3.DocsHarvest;

const
  ID_PV = 'Get-HelpVerbList sees a planted verb line and not a continuation';
  ID_CK = 'Get-CaptionKey folds && and ...';
  ID_TM1 = 'Test-CaptionKeyMatch accepts a doc prefix of a live caption';
  ID_TM2 = 'Test-CaptionKeyMatch rejects an unrelated key';
  ID_CAPS = 'live captions harvested (>= 40)';
  ID_ABOUT = 'a real caption is present';
  ID_INV = 'an invented caption is absent';
  ID_REP = 'a Reports catalog caption is present';
  ID_CMD = 'a Cmd152 command-unit caption is present (Cmd.FixMarker)';
  ID_DLG = 'dialog buttons harvested apart (Fix)';
  ID_NOTMAIN = 'and they are not main-menu captions (-ExcludeDialogButtons)';
  ID_CTL = 'menu items assigned with .Caption := still are (control)';
  ID_S1 = 'synthetic: a TMenuItem caption stays a menu caption (positive control)';
  ID_S2 = 'synthetic: TButton (multi-var decl), TBitBtn (inline var) and TSpeedButton (.Create) captions are dialog buttons';
  ID_S3 = 'synthetic: and none of them is a menu caption';
  ID_S4 = 'without -ExcludeDialogButtons the docs-sync harvest is unchanged (buttons included)';
  ID_DS1 = 'docs-sync no longer defines its own Get-CaptionKey';
  ID_DS2 = 'docs-sync uses the shared harvest';
  ID_EXT = 'docs-sync exemptions TSV carries verb rows (control: fails when a verb row is missing)';
  ID_POS = 'POSITIVE CONTROL: the set comparison is equal for equal sets and names a seeded difference';
  ID_DUMP = 'featuregen dump-live succeeds';
  ID_NONTRIV = 'both harvests are non-trivial (verbs >= 20, captions >= 40)';
  ID_VERBS = 'help verbs: the guards'' harvest == featuregen''s';
  ID_CAPEQ = 'menu captions: the guards'' harvest == featuregen''s';
  SKIP_FG = 'SKIP: src\tools\featuregen\featuregen.exe is not built (FEATUREGEN_EXE overrides)';
  SEP = #9;
  { 2.7: OK and Cancel of the shared dialogs come from AddBottomButton, whose text no harvest reads; Fix is the button left in the menu units }
  DLG_WANT: array[0..0] of string = ('Fix');
  FG_MIN_VERBS = 20;
  MIN_CAPS = 40;
  PROBE_PAS = 'procedure P;'#13#10'var'#13#10'  MiZz: TMenuItem;'#13#10'  BtnZz, BtnZz2: TButton;'#13#10'begin'#13#10
    + '  MiZz.Caption := ''Zz Menu Probe'';'#13#10'  BtnZz.Caption := ''Zz Button Probe'';'#13#10
    + '  BtnZz2.Caption:= ''Zz Second Button'';'#13#10'  var BitZz: TBitBtn:= TBitBtn.Create(nil);'#13#10
    + '  BitZz.Caption := ''Zz Bit Probe'';'#13#10'  FSpeedZz:= TSpeedButton.Create(nil);'#13#10
    + '  FSpeedZz.Caption := ''Zz Speed Probe'';'#13#10'end;'#13#10;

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
  const PLANTED_HELP: string = 'Usage:'#13#10'  drag-lint query [--name X]'#13#10'  drag-lint zz-planted-verb --x'#13#10'     continuation line'#13#10;
  FRec.Add(ID_PV, string.Join(' ', TT4gDocsHarvest.HelpVerbList(PLANTED_HELP)) = 'query zz-planted-verb');
  FRec.Add(ID_CK, (TT4gDocsHarvest.CaptionKey('Uses && Dependencies') = 'uses & dependencies') and (TT4gDocsHarvest.CaptionKey('Who calls this routine...') = 'who calls this routine')
    and (TT4gDocsHarvest.CaptionKey('Call Graph (Butterfly)...') = 'call graph (butterfly'), TT4gDocsHarvest.CaptionKey('Call Graph (Butterfly)...'));
  FRec.Add(ID_TM1, TT4gDocsHarvest.CaptionKeyMatch('call graph', ['call graph (butterfly)', 'about']));
  FRec.Add(ID_TM2, not TT4gDocsHarvest.CaptionKeyMatch('zz not a real menu item', ['call graph (butterfly)', 'about']));
  var Caps: TT4gStrSet:= TT4gDocsHarvest.LiveMenuCaptions(Repo);
  var Menu: TT4gStrSet:= TT4gDocsHarvest.LiveMenuCaptions(Repo, True);
  try
    FRec.Add(ID_CAPS, Caps.Count >= MIN_CAPS, '(' + IntToStr(Caps.Count) + ')');
    FRec.Add(ID_ABOUT, Caps.Contains('About'), '''About''');
    FRec.Add(ID_INV, not Caps.Contains('Zz Not A Real Menu Item'));
    FRec.Add(ID_REP, Caps.Contains('Who calls this routine...'));
    FRec.Add(ID_CMD, Caps.Contains('Fix with drag-lint (finding at cursor)'));
    var Dlg: TArray<string>:= TT4gDocsHarvest.LiveDialogButtonCaptions(Repo);
    var Missing: Boolean:= False;
    var NotMain: Boolean:= True;
    for var W: string in DLG_WANT do
    begin
      if not TArray.Contains<string>(Dlg, W, TStringComparer.Ordinal) then Missing:= True;
      if Menu.Contains(W) then NotMain:= False;
    end;
    FRec.Add(ID_DLG, not Missing, string.Join('|', Dlg));
    FRec.Add(ID_NOTMAIN, NotMain);
    FRec.Add(ID_CTL, Menu.Contains('Reports') and Menu.Contains('drag-lint (!)'));
  finally
    Menu.Free;
    Caps.Free;
  end;
  var Scr: string:= TDLTemp.NewTestDir('DocsSurfaceHarvestLib', 'synthetic');
  TDirectory.CreateDirectory(TPath.Combine(Scr, 'src\delphi-plugin'));
  TFile.WriteAllText(TPath.Combine(Scr, 'src\delphi-plugin\DragLint.Plugin.Editor.pas'), PROBE_PAS, TEncoding.ASCII);
  Caps:= TT4gDocsHarvest.LiveMenuCaptions(Scr);
  Menu:= TT4gDocsHarvest.LiveMenuCaptions(Scr, True);
  try
    var Buttons: TArray<string>:= TT4gDocsHarvest.LiveDialogButtonCaptions(Scr);
    var Mixed: Integer:= 0;
    for var B: string in Buttons do
      if Menu.Contains(B) then Inc(Mixed);
    FRec.Add(ID_S1, Menu.Contains('Zz Menu Probe'));
    FRec.Add(ID_S2, string.Join('|', Buttons) = 'Zz Bit Probe|Zz Button Probe|Zz Second Button|Zz Speed Probe', string.Join('|', Buttons));
    FRec.Add(ID_S3, Mixed = 0);
    FRec.Add(ID_S4, Caps.Contains('Zz Button Probe'));
  finally
    Menu.Free;
    Caps.Free;
  end;
  var DsText: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4gs3\DLT.T4gs3.DocsSyncGuard.pas'));
  FRec.Add(ID_DS1, not TRegEx.IsMatch(DsText, '(?mi)^function Get-?CaptionKey'));
  FRec.Add(ID_DS2, DsText.Contains('TT4gDocsHarvest.CaptionKey'));
  var Ex: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\parity\docs-sync-exemptions.tsv'));
  FRec.Add(ID_EXT, Ex.Contains(#10 + 'verb' + #9 + 'selftest' + #9) and Ex.Contains(#10 + 'verb' + #9 + 'dump-pp-lex' + #9));
  // The set comparison control: equal sets name nothing, a seeded difference is named on both sides.
  FRec.Add(ID_POS, (Length(OnlyIn(['a', 'b'], ['a', 'b'])) = 0) and (Length(OnlyIn(['a', 'b'], ['a', 'c'])) = 1)
    and (OnlyIn(['a', 'b'], ['a', 'c'])[0] = 'b') and (OnlyIn(['a', 'c'], ['a', 'b'])[0] = 'c'));
  FeatureGenChecks(Repo);
end;

procedure TDLT220psfhelpDocsSurfaceHarvestLibTest.FeatureGenChecks(const pRepo: string);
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
  var Verbs: TArray<string>:= TT4gDocsHarvest.HelpVerbList(TDLProcess.Run(Engine, ['--help']).Both);
  var CapSet: TT4gStrSet:= TT4gDocsHarvest.LiveMenuCaptions(pRepo, True);
  var Caps: TArray<string>;
  try
    Caps:= CapSet.Sorted;
  finally
    CapSet.Free;
  end;
  FRec.Add(ID_NONTRIV, (Length(Verbs) >= FG_MIN_VERBS) and (Length(PortVerbs) >= FG_MIN_VERBS) and (Length(Caps) >= MIN_CAPS)
    and (Length(PortCaps) >= MIN_CAPS), Format('(verbs guards=%d featuregen=%d; captions guards=%d featuregen=%d)',
    [Length(Verbs), Length(PortVerbs), Length(Caps), Length(PortCaps)]));
  var OnlyGuard: TArray<string>:= OnlyIn(Verbs, PortVerbs);
  var OnlyGen: TArray<string>:= OnlyIn(PortVerbs, Verbs);
  FRec.Add(ID_VERBS, Length(OnlyGuard) + Length(OnlyGen) = 0, 'only-guards: ' + Join(OnlyGuard, ', ') + ' | only-featuregen: ' + Join(OnlyGen, ', '));
  OnlyGuard:= OnlyIn(Caps, PortCaps);
  OnlyGen:= OnlyIn(PortCaps, Caps);
  FRec.Add(ID_CAPEQ, Length(OnlyGuard) + Length(OnlyGen) = 0, 'only-guards: ' + Join(OnlyGuard, ' | ') + ' | only-featuregen: ' + Join(OnlyGen, ' | '));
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
  TC4Registry.Add('HarvestLibCheck', [ID_PV, ID_CK, ID_TM1, ID_TM2, ID_CAPS, ID_ABOUT, ID_INV, ID_REP, ID_CMD, ID_DLG, ID_NOTMAIN,
    ID_CTL, ID_S1, ID_S2, ID_S3, ID_S4, ID_DS1, ID_DS2, ID_EXT, ID_POS, ID_DUMP, ID_NONTRIV, ID_VERBS, ID_CAPEQ]);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpDocsSurfaceHarvestLibTest);

end.
