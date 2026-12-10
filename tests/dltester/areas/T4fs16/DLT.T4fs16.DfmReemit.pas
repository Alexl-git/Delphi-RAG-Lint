unit DLT.T4fs16.DfmReemit;

/// <summary>Twin of run_dfm_reemit.ps1 (Track 3 Batch 2a-i): the pure DFM component re-emit engine, driven through the hidden `convert-reemit` verb on a tiny F/T fixture (ReemitFix.pas) indexed into a scratch DB: 1:1 rename, moved depth, #ignore, unmapped drop, #default (fallback, dotted, superseded), collections, binary, owned parts, #mapping / #apply, sparse .dfm default resolution, set defaults, stored veto, #remove, enum casts, usage exit.</summary>
/// <remarks>Twin of run_dfm_reemit.ps1, check for check (126 checks, every Check label of the runner, same patterns, same arms). The runner's `-match` is case-insensitive, so the twin's matches are (DLT.T4fs16.Common TT16.Rx); the JSON report is read as ConvertFrom-Json does. The engine is TDLEngine; each call passes the runner's argv (--from-block / --rules / --from / --to / --db, plus --castlib for the enum cases) and keeps stdout only, like the runner's capture. Scratch from TC4Fx. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_dfm_reemit.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16DfmReemitTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FDb: string;
    FExit: Integer;
    function Reemit(const pBlock, pRules, pFrom, pTo: string): string;
    function ReemitCast(const pBlock, pRules, pCast, pFrom, pTo: string): string;
    procedure Cases1To12;
    procedure Cases13To21;
    procedure Cases22To30;
    procedure Cases31To34;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16DfmReemitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.T4fs16.Common,
  DLT.T4fs16.DfmReemitFix;

const
  FromC = 'ReemitFix.TFromC';
  ToC = 'ReemitFix.TToC';
  FromD = 'ReemitFix.TFromD';
  ToD = 'ReemitFix.TToD';
  CrLf = #13#10;
  ClasslessHdr = '(?m)^[ \t]*object[ \t]+[A-Za-z_]\w*[ \t]*\r?$';

/// <summary>The runners' "a.b -eq 'x'" on a JSON member: case-insensitive text equality.</summary>
function EqStr(pV: TJSONValue; const pPath, pWant: string): Boolean;
begin
  Result:= (TT16.Get(pV, pPath) <> nil) and SameText(TT16.Str(pV, pPath), pWant);
end;

/// <summary>The first element of a member list, or nil (the runners' "if ($ds.Count -gt 0) { $ds[0] } else { $null }").</summary>
function First(const pItems: TArray<TJSONValue>): TJSONValue;
begin
  Result:= (if Length(pItems) > 0 then pItems[0] else nil);
end;

/// <summary>The report notes that match 'may diverge', joined by ' | ' (the runners' Where-Object ... -join).</summary>
function DivergeNote(pJ: TJSONValue): string;
begin
  var Hits: TArray<string>:= nil;
  for var N: string in TT16.Strs(pJ, 'report.notes') do
    if TT16.Rx(N, 'may diverge') then
      Hits:= Hits + [N];
  Result:= string.Join(' | ', Hits);
end;

/// <summary>All report notes joined by ' | ' (the runners' detail text).</summary>
function Notes(pJ: TJSONValue): string;
begin
  Result:= string.Join(' | ', TT16.Strs(pJ, 'report.notes'));
end;

function TDLT4fs16DfmReemitTest.Reemit(const pBlock, pRules, pFrom, pTo: string): string;
begin
  var Bf: string:= FFx.P('block.dfm');
  var Rf: string:= FFx.P('rules.txt');
  TFile.WriteAllText(Bf, pBlock, TEncoding.ASCII);
  TFile.WriteAllText(Rf, pRules, TEncoding.ASCII);
  var R: TDLRunResult:= TDLEngine.Run(['convert-reemit', '--from-block', Bf, '--rules', Rf, '--from', pFrom, '--to', pTo, '--db', FDb], FFx.Work);
  FExit:= R.ExitCode;
  Result:= TT16.OutText(R);
end;

function TDLT4fs16DfmReemitTest.ReemitCast(const pBlock, pRules, pCast, pFrom, pTo: string): string;
begin
  var Bf: string:= FFx.P('block.dfm');
  var Rf: string:= FFx.P('rules.txt');
  var Cf: string:= FFx.P('casts.castlib');
  TFile.WriteAllText(Bf, pBlock, TEncoding.ASCII);
  TFile.WriteAllText(Rf, pRules, TEncoding.ASCII);
  TFile.WriteAllText(Cf, pCast, TEncoding.ASCII);
  var R: TDLRunResult:= TDLEngine.Run(['convert-reemit', '--from-block', Bf, '--rules', Rf, '--from', pFrom, '--to', pTo, '--db', FDb, '--castlib', Cf], FFx.Work);
  FExit:= R.ExitCode;
  Result:= TT16.OutText(R);
end;

procedure TDLT4fs16DfmReemitTest.Cases1To12;
begin
  var O1: string:= Reemit('object C1: TFromC' + CrLf + '  Caption = ''Hi''' + CrLf + 'end' + CrLf, '#convert TFromC -> TToC' + CrLf + '#link Text <- Caption' + CrLf, FromC, ToC);
  FRec.Add('rename exit 0', FExit = 0, 'out=' + O1);
  FRec.Add('rename emits Text = ''Hi''', TT16.Rx(O1, 'Text\s*=\s*''Hi'''), 'out=' + O1);
  FRec.Add('rename T class TToC', TT16.Rx(O1, 'object C1: TToC'), 'out=' + O1);

  var O2: string:= Reemit('object C1: TFromC' + CrLf + '  object Font: TFont2' + CrLf + '    Size = 12' + CrLf + '  end' + CrLf + 'end' + CrLf,
    '#convert TFromC -> TToC' + CrLf + '#link Style.Active.Font.Size <- Font.Size' + CrLf, FromC, ToC);
  FRec.Add('moved-depth exit 0', FExit = 0, 'out=' + O2);
  var J2: TJSONValue:= TT16.Json(O2);
  try
    var D2: string:= TT16.Str(J2, 'dfm');
    FRec.Add('moved-depth writes the DOTTED path Style.Active.Font.Size', TT16.Rx(D2, 'Style\.Active\.Font\.Size\s*=\s*12'), 'dfm=' + D2);
    FRec.Add('moved-depth emits NO classless object header', not TT16.Rx(D2, ClasslessHdr), 'dfm=' + D2);
    FRec.Add('moved-depth DISCRIMINATION the root header is still CLASSED', TT16.Rx(D2, 'object C1: TToC'), 'dfm=' + D2);
  finally
    J2.Free;
  end;
  FRec.Add('moved-depth Size = 12 present', TT16.Rx(O2, 'Size\s*=\s*12'), 'out=' + O2);
  FRec.Add('moved-depth Created lists Style.Active.Font', TT16.Rx(O2, 'Style\.Active\.Font'), 'out=' + O2);

  var O3: string:= Reemit('object C1: TFromC' + CrLf + '  TabOrder = 3' + CrLf + 'end' + CrLf, '#convert TFromC -> TToC' + CrLf + '#ignore TabOrder' + CrLf, FromC, ToC);
  FRec.Add('ignore: TabOrder in ignored', TT16.Rx(O3, '"ignored"[^]]*TabOrder'), 'out=' + O3);
  FRec.Add('ignore: TabOrder NOT in dropped', not TT16.Rx(O3, '"dropped"[^]]*TabOrder'), 'out=' + O3);

  var O4: string:= Reemit('object C1: TFromC' + CrLf + '  Hint = ''x''' + CrLf + 'end' + CrLf, '#convert TFromC -> TToC' + CrLf, FromC, ToC);
  FRec.Add('unmapped Hint in dropped', TT16.Rx(O4, '"dropped"[^]]*Hint'), 'out=' + O4);

  var O5: string:= Reemit('object C1: TFromC' + CrLf + '  Caption = ''Hi''' + CrLf + 'end' + CrLf,
    '#convert TFromC -> TToC' + CrLf + '#link Text <- Caption' + CrLf + '#default Enabled = False' + CrLf, FromC, ToC);
  FRec.Add('default Enabled = False emitted', TT16.Rx(O5, 'Enabled\s*=\s*False'), 'out=' + O5);

  var O6: string:= Reemit('object C1: TFromC' + CrLf + '  Caption = ''Hi''' + CrLf + 'end' + CrLf, '#link Text <- Caption' + CrLf, FromC, ToC);
  FRec.Add('no #convert exit 1', FExit = 1, 'exit=' + IntToStr(FExit) + '; out=' + O6);
  FRec.Add('no #convert error names header', TT16.Rx(O6, 'convert'), 'out=' + O6);

  var O7: string:= Reemit('object C1: TFromC' + CrLf + '  Caption = ''Hi''' + CrLf + '  object Font: TFont2' + CrLf + '    Size = 9' + CrLf + '  end' + CrLf + 'end' + CrLf,
    '#convert TFromC -> TFromC' + CrLf + '#link Caption <- Caption' + CrLf, FromC, FromC);
  FRec.Add('round-trip exit 0', FExit = 0, 'out=' + O7);
  FRec.Add('round-trip keeps Caption', TT16.Rx(O7, 'Caption\s*=\s*''Hi'''), 'out=' + O7);
  FRec.Add('round-trip keeps nested Font/Size', TT16.Rx(O7, 'object Font') and TT16.Rx(O7, 'Size\s*=\s*9'), 'out=' + O7);

  var O8: string:= Reemit('object C1: TFromC' + CrLf + '  Fields = <' + CrLf + '    item' + CrLf + '      Name = ''A''' + CrLf + '    end>' + CrLf + 'end' + CrLf,
    '#convert TFromC -> TToC' + CrLf + '#link Data.Fields <- Fields' + CrLf, FromC, ToC);
  FRec.Add('collection relocate exit 0', FExit = 0, 'out=' + O8);
  FRec.Add('collection items unchanged (Name A)', TT16.Rx(O8, 'Name\s*=\s*''A'''), 'out=' + O8);
  FRec.Add('collection relocate Note recorded', TT16.Rx(O8, '"notes"[^]]*relocated'), 'out=' + O8);

  var O9: string:= Reemit('object C1: TFromC' + CrLf + '  Layout = {0A0B0C}' + CrLf + 'end' + CrLf, '#convert TFromC -> TToC' + CrLf + '#link Layout <- Layout' + CrLf, FromC, ToC);
  FRec.Add('binary same-type copied', TT16.Rx(O9, 'Layout\s*=\s*\{0A0B0C\}'), 'out=' + O9);

  var O10: string:= Reemit('object C1: TFromC' + CrLf + '  object Col1: TOldCol' + CrLf + '    Width = 5' + CrLf + '  end' + CrLf + 'end' + CrLf,
    '#convert TFromC -> TToC' + CrLf + '#note owned:TOldCol' + CrLf, FromC, ToC);
  FRec.Add('owned-part-no-rule in ownedParts', TT16.Rx(O10, '"ownedParts"[^]]*TOldCol'), 'out=' + O10);

  var O11: string:= Reemit('object C1: TFromC' + CrLf + '  object Btn1: TButton' + CrLf + '    Caption = ''OK''' + CrLf + '  end' + CrLf + 'end' + CrLf, '#convert TFromC -> TToC' + CrLf, FromC, ToC);
  FRec.Add('contained child kept', TT16.Rx(O11, 'object Btn1: TButton'), 'out=' + O11);
  FRec.Add('contained child NOT in ownedParts', not TT16.Rx(O11, '"ownedParts"[^]]*TButton'), 'out=' + O11);

  var O12: string:= Reemit('object C1: TFromC' + CrLf + '  object Col1: TOldCol2' + CrLf + '    Width = 5' + CrLf + '  end' + CrLf + 'end' + CrLf,
    '#convert TFromC -> TToC' + CrLf + '#convert TOldCol2 -> TNewCol2' + CrLf + '#link Width <- Width' + CrLf, FromC, ToC);
  FRec.Add('owned-part-with-rule exit 0', FExit = 0, 'out=' + O12);
  FRec.Add('owned-part-with-rule emits OWN target TNewCol2', TT16.Rx(O12, 'object Col1: TNewCol2'), 'out=' + O12);
  FRec.Add('owned-part-with-rule does NOT emit parent target TToC for the part', not TT16.Rx(O12, 'object Col1: TToC'), 'out=' + O12);
  FRec.Add('owned-part-with-rule does NOT leave unconverted TOldCol2', not TT16.Rx(O12, 'object Col1: TOldCol2'), 'out=' + O12);
  FRec.Add('owned-part-with-rule keeps Width = 5', TT16.Rx(O12, 'Width\s*=\s*5'), 'out=' + O12);
end;

procedure TDLT4fs16DfmReemitTest.Cases13To21;
begin
  var RMap: string:= '#mapping ModeMap from U.TMode to U.TDst' + CrLf + '#mapping ModeMap #when Mode = omB -> Mode2 = nmB' + CrLf +
    '#mapping ModeMap #else -> Mode2 = nmDefault' + CrLf + '#convert TFromC -> TToC' + CrLf + '#apply ModeMap' + CrLf;
  var O13: string:= Reemit('object C1: TFromC' + CrLf + '  Mode = omB' + CrLf + 'end' + CrLf, RMap, FromC, ToC);
  FRec.Add('mapping #when exit 0', FExit = 0, 'out=' + O13);
  FRec.Add('mapping #when emits the mapped value Mode2 = nmB', TT16.Rx(O13, 'Mode2\s*=\s*nmB'), 'out=' + O13);
  FRec.Add('mapping #when consumes the F leaf (no bare Mode =)', not TT16.Rx(O13, '(?m)^\s*Mode\s*='), 'out=' + O13);
  FRec.Add('mapping #when reports nothing NOT-applied', TT16.Rx(O13, '"notApplied":\[\]'), 'out=' + O13);

  var O14: string:= Reemit('object C1: TFromC' + CrLf + '  Mode = omA' + CrLf + 'end' + CrLf, RMap, FromC, ToC);
  FRec.Add('mapping #else exit 0', FExit = 0, 'out=' + O14);
  FRec.Add('mapping #else emits the fallback value Mode2 = nmDefault', TT16.Rx(O14, 'Mode2\s*=\s*nmDefault'), 'out=' + O14);
  FRec.Add('mapping #else reports nothing NOT-applied', TT16.Rx(O14, '"notApplied":\[\]'), 'out=' + O14);

  var RNoElse: string:= '#mapping ModeMap from U.TMode to U.TDst' + CrLf + '#mapping ModeMap #when Mode = omB -> Mode2 = nmB' + CrLf +
    '#convert TFromC -> TToC' + CrLf + '#apply ModeMap' + CrLf;
  var O15: string:= Reemit('object C1: TFromC' + CrLf + '  Mode = omZ' + CrLf + 'end' + CrLf, RNoElse, FromC, ToC);
  FRec.Add('mapping unmatched exit 0', FExit = 0, 'out=' + O15);
  FRec.Add('mapping unmatched records notApplied naming the mapping', TT16.Rx(O15, '"mapName"\s*:\s*"ModeMap"'), 'out=' + O15);
  FRec.Add('mapping unmatched notApplied carries the unmatched value', TT16.Rx(O15, '"value"\s*:\s*"omZ"'), 'out=' + O15);
  FRec.Add('mapping unmatched notApplied carries the source path', TT16.Rx(O15, '"path"\s*:\s*"Mode"'), 'out=' + O15);
  FRec.Add('mapping unmatched notApplied carries the #apply rule line (4)', TT16.Rx(O15, '"ruleLine"\s*:\s*4'), 'out=' + O15);
  FRec.Add('mapping unmatched emits NO invented Mode2', not TT16.Rx(O15, 'Mode2'), 'out=' + O15);

  var O16: string:= Reemit('object C1: TFromC' + CrLf + '  Caption = ''x''' + CrLf + 'end' + CrLf, RMap, FromC, ToC);
  FRec.Add('mapping absent-source exit 0', FExit = 0, 'out=' + O16);
  FRec.Add('mapping absent-source records a mappingNote', TT16.Rx(O16, '"mappingNotes"\s*:\s*\[\s*"[^"]*ModeMap'), 'out=' + O16);
  FRec.Add('mapping absent-source reports nothing NOT-applied', TT16.Rx(O16, '"notApplied":\[\]'), 'out=' + O16);
  FRec.Add('mapping absent-source does NOT fire the #else', not TT16.Rx(O16, 'nmDefault'), 'out=' + O16);

  var O17: string:= Reemit('object C1: TFromC' + CrLf + '  Caption = ''Hi''' + CrLf + 'end' + CrLf,
    '#convert TFromC -> TToC' + CrLf + '#link Text <- Caption' + CrLf + '#default Text = ''Zzz''' + CrLf, FromC, ToC);
  FRec.Add('default-superseded exit 0', FExit = 0, 'out=' + O17);
  var J17: TJSONValue:= TT16.Json(O17);
  try
    FRec.Add('default-superseded keeps the SOURCE value Text = ''Hi''', TT16.Rx(TT16.Str(J17, 'dfm'), 'Text\s*=\s*''Hi'''), 'dfm=' + TT16.Str(J17, 'dfm'));
    FRec.Add('default-superseded does NOT write the #default value into the DFM', not TT16.Rx(TT16.Str(J17, 'dfm'), 'Zzz'), 'dfm=' + TT16.Str(J17, 'dfm'));
    var Ds17: TArray<TJSONValue>:= TT16.Items(J17, 'report.defaultsSuperseded');
    var D17: TJSONValue:= First(Ds17);
    FRec.Add('default-superseded records exactly one superseded #default', Length(Ds17) = 1, 'out=' + O17);
    FRec.Add('default-superseded names the T path', (D17 <> nil) and EqStr(D17, 'path', 'Text'), 'out=' + O17);
    FRec.Add('default-superseded carries the #default rule line (3)', (D17 <> nil) and EqStr(D17, 'ruleLine', '3'), 'out=' + O17);
    FRec.Add('default-superseded carries the value that WON', (D17 <> nil) and TT16.Rx(TT16.Str(D17, 'existing'), 'Hi'), 'out=' + O17);
    FRec.Add('default-superseded carries the ignored default value', (D17 <> nil) and TT16.Rx(TT16.Str(D17, 'value'), 'Zzz'), 'out=' + O17);
  finally
    J17.Free;
  end;

  var O18: string:= Reemit('object C1: TFromC' + CrLf + '  Caption = ''Hi''' + CrLf + 'end' + CrLf,
    '#convert TFromC -> TToC' + CrLf + '#link Text <- Caption' + CrLf + '#default Enabled = False' + CrLf, FromC, ToC);
  FRec.Add('T-only #default exit 0', FExit = 0, 'out=' + O18);
  var J18: TJSONValue:= TT16.Json(O18);
  try
    FRec.Add('T-only #default still fires (Enabled = False)', TT16.Rx(TT16.Str(J18, 'dfm'), 'Enabled\s*=\s*False'), 'dfm=' + TT16.Str(J18, 'dfm'));
    FRec.Add('T-only #default keeps the linked Text = ''Hi''', TT16.Rx(TT16.Str(J18, 'dfm'), 'Text\s*=\s*''Hi'''), 'dfm=' + TT16.Str(J18, 'dfm'));
    FRec.Add('T-only #default reports nothing superseded', Length(TT16.Items(J18, 'report.defaultsSuperseded')) = 0, 'out=' + O18);  // dl:ok duplicate-code@3300 -- REVIEWED 2026-12-09 DTEST4F: the twin repeats the runner's own case-by-case shape (Reemit, parse, check) 1:1 so each runner check keeps its own line
  finally
    J18.Free;
  end;

  var O19: string:= Reemit('object C1: TFromC' + CrLf + '  Hint = ''x''' + CrLf + 'end' + CrLf,
    '#convert TFromC -> TToC' + CrLf + '#link Text <- Caption' + CrLf + '#default Text = ''Zzz''' + CrLf, FromC, ToC);
  FRec.Add('absent-source #default exit 0', FExit = 0, 'out=' + O19);
  var J19: TJSONValue:= TT16.Json(O19);
  try
    FRec.Add('absent-source #default fires (Text = ''Zzz'')', TT16.Rx(TT16.Str(J19, 'dfm'), 'Text\s*=\s*''Zzz'''), 'dfm=' + TT16.Str(J19, 'dfm'));
    FRec.Add('absent-source #default reports nothing superseded', Length(TT16.Items(J19, 'report.defaultsSuperseded')) = 0, 'out=' + O19);
  finally
    J19.Free;
  end;

  var O20: string:= Reemit('object C1: TFromC' + CrLf + '  object Font: TFont2' + CrLf + '    Size = 12' + CrLf + '  end' + CrLf + 'end' + CrLf,
    '#convert TFromC -> TToC' + CrLf + '#link Style.Active.Font.Size <- Font.Size' + CrLf + '#default Style.Active.Font.Size = 99' + CrLf, FromC, ToC);
  FRec.Add('dotted default-superseded exit 0', FExit = 0, 'out=' + O20);
  var J20: TJSONValue:= TT16.Json(O20);
  try
    var Ds20: TArray<TJSONValue>:= TT16.Items(J20, 'report.defaultsSuperseded');
    var D20: TJSONValue:= First(Ds20);
    FRec.Add('dotted: the carried Size = 12 survives', TT16.Rx(TT16.Str(J20, 'dfm'), 'Size\s*=\s*12'), 'dfm=' + TT16.Str(J20, 'dfm'));
    FRec.Add('dotted: the #default 99 is NOT written', not TT16.Rx(TT16.Str(J20, 'dfm'), 'Size\s*=\s*99'), 'dfm=' + TT16.Str(J20, 'dfm'));
    FRec.Add('dotted: exactly one superseded #default', Length(Ds20) = 1, 'out=' + O20);
    FRec.Add('dotted: the report names the FULL dotted path', (D20 <> nil) and EqStr(D20, 'path', 'Style.Active.Font.Size'), 'out=' + O20);
    FRec.Add('dotted: the report carries the value that won (12)', (D20 <> nil) and TT16.Rx(TT16.Str(D20, 'existing'), '12'), 'out=' + O20);
  finally
    J20.Free;
  end;

  var O21: string:= Reemit('object C1: TFromC' + CrLf + 'end' + CrLf, '#convert TFromC -> TToC' + CrLf + '#default Style.Active.Font.Size = 99' + CrLf, FromC, ToC);
  FRec.Add('dotted control exit 0', FExit = 0, 'out=' + O21);
  var J21: TJSONValue:= TT16.Json(O21);
  try
    FRec.Add('dotted control: the #default fires (Size = 99)', TT16.Rx(TT16.Str(J21, 'dfm'), 'Size\s*=\s*99'), 'dfm=' + TT16.Str(J21, 'dfm'));
    FRec.Add('dotted control: the intermediates appear as a DOTTED path', TT16.Rx(TT16.Str(J21, 'dfm'), 'Style\.Active\.Font\.Size\s*=\s*99'), 'dfm=' + TT16.Str(J21, 'dfm'));
    FRec.Add('dotted control: no classless object header was emitted', not TT16.Rx(TT16.Str(J21, 'dfm'), ClasslessHdr), 'dfm=' + TT16.Str(J21, 'dfm'));
    FRec.Add('dotted control: nothing reported superseded', Length(TT16.Items(J21, 'report.defaultsSuperseded')) = 0, 'out=' + O21);
  finally
    J21.Free;
  end;
end;

procedure TDLT4fs16DfmReemitTest.Cases22To30;
begin
  var RDef: string:= '#mapping DM from ReemitFix.TDefMode to ReemitFix.TToD' + CrLf + '#mapping DM #when Mode = dmA -> Mode2 = dmB' + CrLf +
    '#convert TFromD -> TToD' + CrLf + '#apply DM' + CrLf;
  var O22: string:= Reemit('object C1: TFromD' + CrLf + 'end' + CrLf, RDef, FromD, ToD);
  FRec.Add('sparse mapping exit 0', FExit = 0, 'out=' + O22);
  var J22: TJSONValue:= TT16.Json(O22);
  try
    FRec.Add('sparse mapping: the #when fires on the resolved default (Mode2 = dmB)', TT16.Rx(TT16.Str(J22, 'dfm'), 'Mode2\s*=\s*dmB'), 'dfm=' + TT16.Str(J22, 'dfm'));
    FRec.Add('sparse mapping: no absent-source note is reported', Length(TT16.Items(J22, 'report.mappingNotes')) = 0, 'out=' + O22);
  finally
    J22.Free;
  end;

  var RPlain: string:= '#mapping PM from ReemitFix.TDefMode to ReemitFix.TToD' + CrLf + '#mapping PM #when Plain = 5 -> Plain2 = 7' + CrLf +
    '#convert TFromD -> TToD' + CrLf + '#apply PM' + CrLf;
  var O23: string:= Reemit('object C1: TFromD' + CrLf + 'end' + CrLf, RPlain, FromD, ToD);
  FRec.Add('no-default-clause exit 0', FExit = 0, 'out=' + O23);
  var J23: TJSONValue:= TT16.Json(O23);
  try
    FRec.Add('no-default-clause: NOTHING is invented for Plain2', not TT16.Rx(TT16.Str(J23, 'dfm'), 'Plain2'), 'dfm=' + TT16.Str(J23, 'dfm'));
    FRec.Add('no-default-clause: the absent-source note still fires, and says why', TT16.AnyRx(TT16.Strs(J23, 'report.mappingNotes'), 'no default clause'), 'out=' + O23);
  finally
    J23.Free;
  end;

  var O24: string:= Reemit('object C1: TFromD' + CrLf + 'end' + CrLf, '#convert TFromD -> TToD' + CrLf + '#link Mode2 <- Mode' + CrLf, FromD, ToD);
  FRec.Add('link-default exit 0', FExit = 0, 'out=' + O24);
  var J24: TJSONValue:= TT16.Json(O24);
  try
    var Dr24: TArray<TJSONValue>:= TT16.Items(J24, 'report.defaultsResolved');
    FRec.Add('link-default: F''s resolved default is written (Mode2 = dmA)', TT16.Rx(TT16.Str(J24, 'dfm'), 'Mode2\s*=\s*dmA'), 'dfm=' + TT16.Str(J24, 'dfm'));
    FRec.Add('link-default: T''s OWN default is NOT what lands (not dmC)', not TT16.Rx(TT16.Str(J24, 'dfm'), 'dmC'), 'dfm=' + TT16.Str(J24, 'dfm'));
    FRec.Add('link-default: the resolution is reported', Length(Dr24) = 1, 'out=' + O24);
    FRec.Add('link-default: the report names source, target and value',
      (Length(Dr24) = 1) and EqStr(Dr24[0], 'fromPath', 'Mode') and EqStr(Dr24[0], 'toPath', 'Mode2') and EqStr(Dr24[0], 'value', 'dmA'), 'out=' + O24);
    FRec.Add('link-default: the blanket divergence warning is GONE', not TT16.AnyRx(TT16.Strs(J24, 'report.notes'), 'may diverge'), 'notes=' + Notes(J24));
  finally
    J24.Free;
  end;

  var O25: string:= Reemit('object C1: TFromD' + CrLf + 'end' + CrLf, '#convert TFromD -> TToD' + CrLf + '#link Same2 <- Same' + CrLf, FromD, ToD);
  FRec.Add('explicit-emit exit 0', FExit = 0, 'out=' + O25);
  var J25: TJSONValue:= TT16.Json(O25);
  try
    FRec.Add('explicit-emit: written even though it equals T''s own default', TT16.Rx(TT16.Str(J25, 'dfm'), 'Same2\s*=\s*True'), 'dfm=' + TT16.Str(J25, 'dfm'));
  finally
    J25.Free;
  end;

  var O26: string:= Reemit('object C1: TFromD' + CrLf + 'end' + CrLf, '#convert TFromD -> TToD' + CrLf + '#link Plain2 <- Plain' + CrLf, FromD, ToD);
  FRec.Add('unresolved-note exit 0', FExit = 0, 'out=' + O26);
  var J26: TJSONValue:= TT16.Json(O26);
  try
    FRec.Add('unresolved-note: nothing is invented for Plain2', not TT16.Rx(TT16.Str(J26, 'dfm'), 'Plain2'), 'dfm=' + TT16.Str(J26, 'dfm'));
    FRec.Add('unresolved-note: the note names the offending property', TT16.AnyRx(TT16.Strs(J26, 'report.notes'), 'Plain'), 'notes=' + Notes(J26));
  finally
    J26.Free;
  end;

  var O27: string:= Reemit('object C1: TFromD' + CrLf + '  object Col1: TOldColD' + CrLf + '    Width = 5' + CrLf + '  end' + CrLf + 'end' + CrLf,
    '#convert TFromD -> TToD' + CrLf + '#link Mode2 <- Mode' + CrLf + '#convert TOldColD -> TNewColD' + CrLf + '#link Width <- Width' + CrLf + '#link Shown <- Visible' + CrLf, FromD, ToD);
  FRec.Add('owned-part exit 0', FExit = 0, 'out=' + O27);
  var J27: TJSONValue:= TT16.Json(O27);
  try
    var Dfm27: string:= TT16.Str(J27, 'dfm');
    var Col27: TMatch:= TRegEx.Match(Dfm27, '(?s)object Col1: TNewColD(.*?)\r?\n  end');
    var Col27Body: string:= (if Col27.Success then Col27.Groups[1].Value else '');
    FRec.Add('owned-part: the part block was located', Col27Body <> '', 'dfm=' + Dfm27);
    FRec.Add('owned-part: the part keeps its own streamed Width = 5', TT16.Rx(Col27Body, 'Width\s*=\s*5'), 'part=' + Col27Body);
    FRec.Add('owned-part: the PARENT''s property is NOT injected into the part', not TT16.Rx(Col27Body, 'Mode2'), 'part=' + Col27Body);
    FRec.Add('owned-part: the part does NOT get a value resolved from the PARENT''s tree', not TT16.Rx(Col27Body, 'Shown'), 'part=' + Col27Body);
    FRec.Add('owned-part: a part-only target is NOT written onto the parent (TToD has no Shown)', not TT16.Rx(Dfm27, '(?m)^  Shown\s*='), 'dfm=' + Dfm27);
    FRec.Add('owned-part: CONTROL -- the parent''s own default still resolves (Mode2 = dmA)', TT16.Rx(Dfm27, '(?m)^  Mode2\s*=\s*dmA'), 'dfm=' + Dfm27);  // dl:ok duplicate-code@2e4e -- REVIEWED 2026-12-09 DTEST4F: the twin repeats the runner's own case-by-case shape (Reemit, parse, check) 1:1 so each runner check keeps its own line
  finally
    J27.Free;
  end;

  var O28: string:= Reemit('object C1: TFromD' + CrLf + 'end' + CrLf, '#convert TFromD -> TToD' + CrLf + '#link Anchors2 <- Anchors' + CrLf, FromD, ToD);
  FRec.Add('set-default exit 0', FExit = 0, 'out=' + O28);
  var J28: TJSONValue:= TT16.Json(O28);
  try
    FRec.Add('set-default: the whole set literal is emitted, not a truncated prefix', TT16.Rx(TT16.Str(J28, 'dfm'), '(?m)^\s*Anchors2\s*=\s*\[odA, odB\]\s*$'), 'dfm=' + TT16.Str(J28, 'dfm'));
  finally
    J28.Free;
  end;

  var B29: string:= 'object C1: TFromD' + CrLf + 'end' + CrLf;
  var O29: string:= Reemit(B29, '#convert TFromD -> TToD' + CrLf + '#link Guarded2 <- Guarded' + CrLf, FromD, ToD);  // dl:ok duplicate-code@044a -- REVIEWED 2026-12-09 DTEST4F: the twin repeats the runner's own case-by-case shape (Reemit, parse, check) 1:1 so each runner check keeps its own line
  FRec.Add('stored-veto exit 0', FExit = 0, 'out=' + O29);
  var J29: TJSONValue:= TT16.Json(O29);
  try
    FRec.Add('stored-veto: nothing is carried for a conditionally-stored source', not TT16.Rx(TT16.Str(J29, 'dfm'), 'Guarded2'), 'dfm=' + TT16.Str(J29, 'dfm'));
    FRec.Add('stored-veto: it is REPORTED as unresolved rather than dropped in silence', TT16.AnyRx(TT16.Strs(J29, 'report.notes'), 'may diverge.*Guarded'), 'notes=' + Notes(J29));
  finally
    J29.Free;
  end;

  var O29b: string:= Reemit(B29, '#convert TFromD -> TToD' + CrLf + '#link Guarded2 <- Guarded' + CrLf + '#convert TOldColD -> TNewColD' + CrLf + '#link Guarded2 <- Guarded' + CrLf +
    '#link Guarded2 <- Guarded' + CrLf, FromD, ToD);
  var J29b: TJSONValue:= TT16.Json(O29b);
  try
    var Div29b: string:= DivergeNote(J29b);
    FRec.Add('diverge-dedup: CONTROL -- the note still fires and names Guarded', TT16.Rx(Div29b, 'Guarded'), 'notes=' + Notes(J29b));
    FRec.Add('diverge-dedup: Guarded is named exactly ONCE although three #links name it', TT16.CountRx(Div29b, '\bGuarded\b') = 1, 'note=' + Div29b);
  finally
    J29b.Free;
  end;

  var O29c: string:= Reemit(B29, '#convert TFromD -> TToD' + CrLf + '#link Name <- Name' + CrLf + '#link OnPing <- OnPing' + CrLf + '#link Guarded2 <- Guarded' + CrLf, FromD, ToD);
  var J29c: TJSONValue:= TT16.Json(O29c);
  try
    var Div29c: string:= DivergeNote(J29c);
    FRec.Add('diverge-identity: CONTROL -- the note still names Guarded', TT16.Rx(Div29c, '\bGuarded\b'), 'notes=' + Notes(J29c));
    FRec.Add('diverge-identity: Name is not listed', not TT16.Rx(Div29c, '\bName\b'), 'note=' + Div29c);
    FRec.Add('diverge-identity: the event OnPing is not listed', not TT16.Rx(Div29c, '\bOnPing\b'), 'note=' + Div29c);
  finally
    J29c.Free;
  end;

  var O30: string:= Reemit(B29, '#convert TFromD -> TToD' + CrLf + '#link Mode2 <- Mode' + CrLf + '#remove Mode' + CrLf, FromD, ToD);
  FRec.Add('remove-beats-default exit 0', FExit = 0, 'out=' + O30);
  var J30: TJSONValue:= TT16.Json(O30);
  try
    FRec.Add('remove-beats-default: the removed property is not resurrected', not TT16.Rx(TT16.Str(J30, 'dfm'), 'Mode2'), 'dfm=' + TT16.Str(J30, 'dfm'));
  finally
    J30.Free;
  end;
end;

procedure TDLT4fs16DfmReemitTest.Cases31To34;
begin
  var CastMapped: string:= 'enum ModeCast' + CrLf + '  from ReemitFix.TDefMode' + CrLf + '  to ReemitFix.TDstMode' + CrLf + '  map dmA -> xmA' + CrLf + '  map dmB -> xmB' + CrLf + 'end' + CrLf;
  var CastElse: string:= 'enum ModeCast' + CrLf + '  from ReemitFix.TDefMode' + CrLf + '  to ReemitFix.TDstMode' + CrLf + '  map dmA -> xmA' + CrLf + '  else xmC' + CrLf + 'end' + CrLf;
  var RCast: string:= '#convert TFromD -> TToD' + CrLf + '#link Mode3 <- Mode : ModeCast' + CrLf;

  var B31: string:= 'object C1: TFromD' + CrLf + '  Mode = dmB' + CrLf + 'end' + CrLf;
  var O31: string:= ReemitCast(B31, RCast, CastMapped, FromD, ToD);
  FRec.Add('enum-cast exit 0', FExit = 0, 'out=' + O31);
  var J31: TJSONValue:= TT16.Json(O31);
  try
    FRec.Add('enum-cast: the value is translated to the TARGET member (xmB)', TT16.Rx(TT16.Str(J31, 'dfm'), 'Mode3\s*=\s*xmB'), 'dfm=' + TT16.Str(J31, 'dfm'));
    FRec.Add('enum-cast: the SOURCE member name is not copied through', not TT16.Rx(TT16.Str(J31, 'dfm'), 'dmB'), 'dfm=' + TT16.Str(J31, 'dfm'));
    FRec.Add('enum-cast: nothing reported unmapped', Length(TT16.Items(J31, 'report.enumUnmapped')) = 0, 'out=' + O31);
  finally
    J31.Free;
  end;

  var B32: string:= 'object C1: TFromD' + CrLf + '  Mode = dmC' + CrLf + 'end' + CrLf;
  var O32: string:= ReemitCast(B32, RCast, CastMapped, FromD, ToD);
  FRec.Add('enum-cast-unmapped exit 0', FExit = 0, 'out=' + O32);
  var J32: TJSONValue:= TT16.Json(O32);
  try
    var Eu32: TArray<TJSONValue>:= TT16.Items(J32, 'report.enumUnmapped');
    FRec.Add('enum-cast-unmapped: NOTHING is written for the untranslatable value', not TT16.Rx(TT16.Str(J32, 'dfm'), 'Mode3'), 'dfm=' + TT16.Str(J32, 'dfm'));
    FRec.Add('enum-cast-unmapped: it is REPORTED, not dropped in silence', Length(Eu32) = 1, 'out=' + O32);
    FRec.Add('enum-cast-unmapped: the report names the cast and the offending value',
      (Length(Eu32) = 1) and EqStr(Eu32[0], 'castName', 'ModeCast') and EqStr(Eu32[0], 'value', 'dmC'), 'out=' + O32);
    FRec.Add('enum-cast-unmapped: it carries the #link rule line (2)', (Length(Eu32) = 1) and EqStr(Eu32[0], 'ruleLine', '2'), 'out=' + O32);
  finally
    J32.Free;
  end;

  var O33: string:= ReemitCast(B32, RCast, CastElse, FromD, ToD);  // dl:ok duplicate-code@67a3 -- REVIEWED 2026-12-09 DTEST4F: the twin repeats the runner's own case-by-case shape (Reemit, parse, check) 1:1 so each runner check keeps its own line
  FRec.Add('enum-cast-else exit 0', FExit = 0, 'out=' + O33);
  var J33: TJSONValue:= TT16.Json(O33);
  try
    FRec.Add('enum-cast-else: the fallback member is written (xmC)', TT16.Rx(TT16.Str(J33, 'dfm'), 'Mode3\s*=\s*xmC'), 'dfm=' + TT16.Str(J33, 'dfm'));
    FRec.Add('enum-cast-else: nothing reported unmapped', Length(TT16.Items(J33, 'report.enumUnmapped')) = 0, 'out=' + O33);
  finally
    J33.Free;
  end;

  var O34: string:= ReemitCast(B31, '#convert TFromD -> TToD' + CrLf + '#link Mode3 <- Mode : NoSuchCast' + CrLf, CastMapped, FromD, ToD);  // dl:ok duplicate-code@b2c0 -- REVIEWED 2026-12-09 DTEST4F: the twin repeats the runner's own case-by-case shape (Reemit, parse, check) 1:1 so each runner check keeps its own line
  FRec.Add('enum-cast-unknown exit 0', FExit = 0, 'out=' + O34);
  var J34: TJSONValue:= TT16.Json(O34);
  try
    FRec.Add('enum-cast-unknown: an unknown cast passes the value through verbatim', TT16.Rx(TT16.Str(J34, 'dfm'), 'Mode3\s*=\s*dmB'), 'dfm=' + TT16.Str(J34, 'dfm'));
    FRec.Add('enum-cast-unknown: and reports nothing unmapped', Length(TT16.Items(J34, 'report.enumUnmapped')) = 0, 'out=' + O34);
  finally
    J34.Free;
  end;
end;

procedure TDLT4fs16DfmReemitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t16dfmreemit');
  var Src: string:= FFx.P('fixture');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'ReemitFix.pas'), ReemitFixSource, TEncoding.ASCII);
  FDb:= FFx.P('reemit.sqlite');
  var Idx: TDLRunResult:= TDLEngine.Run(['index', Src, '--db', FDb], FFx.Work);
  FRec.Add('index exits 0', Idx.ExitCode = 0, Idx.Both);
  Cases1To12;
  Cases13To21;
  Cases22To30;
  Cases31To34;
  var NoArgs: TDLRunResult:= TDLEngine.Run(['convert-reemit'], FFx.Work);
  FRec.Add('no args exit 2', NoArgs.ExitCode = 2, 'exit=' + IntToStr(NoArgs.ExitCode));
end;

procedure TDLT4fs16DfmReemitTest.TearDownFixture;
begin
  FRec.Free;
  FFx.Free;
end;

procedure TDLT4fs16DfmReemitTest.T1S16DfmReemitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16DfmReemitCheck', ['rename exit 0',
    'rename emits Text = ''Hi''',
    'rename T class TToC',
    'moved-depth exit 0',
    'moved-depth writes the DOTTED path Style.Active.Font.Size',
    'moved-depth emits NO classless object header',
    'moved-depth DISCRIMINATION the root header is still CLASSED',
    'moved-depth Size = 12 present',
    'moved-depth Created lists Style.Active.Font',
    'ignore: TabOrder in ignored',
    'ignore: TabOrder NOT in dropped',
    'unmapped Hint in dropped',
    'default Enabled = False emitted',
    'no #convert exit 1',
    'no #convert error names header',
    'round-trip exit 0',
    'round-trip keeps Caption',
    'round-trip keeps nested Font/Size',
    'collection relocate exit 0',
    'collection items unchanged (Name A)',
    'collection relocate Note recorded',
    'binary same-type copied',
    'owned-part-no-rule in ownedParts',
    'contained child kept',
    'contained child NOT in ownedParts',
    'owned-part-with-rule exit 0',
    'owned-part-with-rule emits OWN target TNewCol2',
    'owned-part-with-rule does NOT emit parent target TToC for the part',
    'owned-part-with-rule does NOT leave unconverted TOldCol2',
    'owned-part-with-rule keeps Width = 5',
    'mapping #when exit 0',
    'mapping #when emits the mapped value Mode2 = nmB',
    'mapping #when consumes the F leaf (no bare Mode =)',
    'mapping #when reports nothing NOT-applied',
    'mapping #else exit 0',
    'mapping #else emits the fallback value Mode2 = nmDefault',
    'mapping #else reports nothing NOT-applied',
    'mapping unmatched exit 0',
    'mapping unmatched records notApplied naming the mapping',
    'mapping unmatched notApplied carries the unmatched value',
    'mapping unmatched notApplied carries the source path',
    'mapping unmatched notApplied carries the #apply rule line (4)',
    'mapping unmatched emits NO invented Mode2',
    'mapping absent-source exit 0',
    'mapping absent-source records a mappingNote',
    'mapping absent-source reports nothing NOT-applied',
    'mapping absent-source does NOT fire the #else',
    'default-superseded exit 0',
    'default-superseded keeps the SOURCE value Text = ''Hi''',
    'default-superseded does NOT write the #default value into the DFM',
    'default-superseded records exactly one superseded #default',
    'default-superseded names the T path',
    'default-superseded carries the #default rule line (3)',
    'default-superseded carries the value that WON',
    'default-superseded carries the ignored default value',
    'T-only #default exit 0',
    'T-only #default still fires (Enabled = False)',
    'T-only #default keeps the linked Text = ''Hi''',
    'T-only #default reports nothing superseded',
    'absent-source #default exit 0',
    'absent-source #default fires (Text = ''Zzz'')',
    'absent-source #default reports nothing superseded',
    'dotted default-superseded exit 0',
    'dotted: the carried Size = 12 survives',
    'dotted: the #default 99 is NOT written',
    'dotted: exactly one superseded #default',
    'dotted: the report names the FULL dotted path',
    'dotted: the report carries the value that won (12)',
    'dotted control exit 0',
    'dotted control: the #default fires (Size = 99)',
    'dotted control: the intermediates appear as a DOTTED path',
    'dotted control: no classless object header was emitted',
    'dotted control: nothing reported superseded',
    'sparse mapping exit 0',
    'sparse mapping: the #when fires on the resolved default (Mode2 = dmB)',
    'sparse mapping: no absent-source note is reported',
    'no-default-clause exit 0',
    'no-default-clause: NOTHING is invented for Plain2',
    'no-default-clause: the absent-source note still fires, and says why',
    'link-default exit 0',
    'link-default: F''s resolved default is written (Mode2 = dmA)',
    'link-default: T''s OWN default is NOT what lands (not dmC)',
    'link-default: the resolution is reported',
    'link-default: the report names source, target and value',
    'link-default: the blanket divergence warning is GONE',
    'explicit-emit exit 0',
    'explicit-emit: written even though it equals T''s own default',
    'unresolved-note exit 0',
    'unresolved-note: nothing is invented for Plain2',
    'unresolved-note: the note names the offending property',
    'owned-part exit 0',
    'owned-part: the part block was located',
    'owned-part: the part keeps its own streamed Width = 5',
    'owned-part: the PARENT''s property is NOT injected into the part',
    'owned-part: the part does NOT get a value resolved from the PARENT''s tree',
    'owned-part: a part-only target is NOT written onto the parent (TToD has no Shown)',
    'owned-part: CONTROL -- the parent''s own default still resolves (Mode2 = dmA)',
    'set-default exit 0',
    'set-default: the whole set literal is emitted, not a truncated prefix',
    'stored-veto exit 0',
    'stored-veto: nothing is carried for a conditionally-stored source',
    'stored-veto: it is REPORTED as unresolved rather than dropped in silence',
    'diverge-dedup: CONTROL -- the note still fires and names Guarded',
    'diverge-dedup: Guarded is named exactly ONCE although three #links name it',
    'diverge-identity: CONTROL -- the note still names Guarded',
    'diverge-identity: Name is not listed',
    'diverge-identity: the event OnPing is not listed',
    'remove-beats-default exit 0',
    'remove-beats-default: the removed property is not resurrected',
    'enum-cast exit 0',
    'enum-cast: the value is translated to the TARGET member (xmB)',
    'enum-cast: the SOURCE member name is not copied through',
    'enum-cast: nothing reported unmapped',
    'enum-cast-unmapped exit 0',
    'enum-cast-unmapped: NOTHING is written for the untranslatable value',
    'enum-cast-unmapped: it is REPORTED, not dropped in silence',
    'enum-cast-unmapped: the report names the cast and the offending value',
    'enum-cast-unmapped: it carries the #link rule line (2)',
    'enum-cast-else exit 0',
    'enum-cast-else: the fallback member is written (xmC)',
    'enum-cast-else: nothing reported unmapped',
    'enum-cast-unknown exit 0',
    'enum-cast-unknown: an unknown cast passes the value through verbatim',
    'enum-cast-unknown: and reports nothing unmapped',
    'index exits 0',
    'no args exit 2']);
  TDUnitX.RegisterTestFixture(TDLT4fs16DfmReemitTest);

end.
