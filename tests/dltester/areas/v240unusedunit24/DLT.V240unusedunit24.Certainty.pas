unit DLT.V240unusedunit24.Certainty;

/// <summary>2.4 UNUSEDUNIT24 (owner ruling O-FP4): unused-unit-in-uses and uses-movable-to-implementation carry a
/// category. certain = auto-fixable; possible = a warning naming its reason code, never auto-fixed. The seven side-effect
/// checks: init/finalization/class-constructor effect into ANOTHER unit (own-unit-only is harmless), registration calls,
/// a class streamed by a .dfm, an interposer class, name shadowing, a use under an unparsed {$IFDEF}, {$R}. A unit that
/// stays linked through another edge ("anchored") loses no side effect when one import goes, so it is certain unless the
/// host has its own initialization (init-order).</summary>
/// <remarks>Spec docs\superpowers\specs\2026-12-22-unusedunit24-certain-possible-design.md section 4: 21 checks -> 21
/// tests, 1:1. One scratch project (prj\), indexed by the lane engine into a scratch DB; lint-all --json once, then the two
/// fixers with --apply on the same scratch tree. Controls (json_parsed, *_ctl_certain, fix_removed_some) keep every
/// negative assertion from passing vacuously. No library DB, no real DB. Category v240unusedunit24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Certain / possible categories of the two uses rules and their fixers.</summary>
  [TestFixture]
  [Category('v240unusedunit24')]
  TDLTV240unusedunit24CertaintyTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, indexes it, lints it once and applies both fixers once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the spec's section 4.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V240unusedunit24Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  RULE_UU = 'unused-unit-in-uses';
  RULE_MV = 'uses-movable-to-implementation';
  CRLF = #13#10;

  IDS: array[0..23] of string = ('json_parsed', 'certainty_on_every_row', 'c1_init_effect_possible',
    'c1_fin_own_only_certain', 'c1_ctor_own_only_certain', 'c1_ctor_effect_possible', 'c2_registration_possible',
    'c2_anchored_certain', 'c8_init_order_possible', 'c3_dfm_possible', 'c3_ctl_certain', 'c6_inactive_possible',
    'c6_ctl_certain', 'c7_resource_possible', 'c7_ctl_certain', 'm4_interposer_possible', 'm5_shadow_possible',
    'm5_member_in_with_certain', 'm5_member_of_self_certain', 'm5_helper_member_possible',
    'm_ctl_certain', 'fix_keeps_possible', 'fix_removed_some', 'mfix_keeps_possible');

type
  /// <summary>One lint row of either rule, as --json writes it.</summary>
  TUuRow = record
    Rule     : string;
    FileName : string;
    Message  : string;
    Certainty: string;
    HasField : Boolean;
  end;

/// <summary>Joins pLines with CRLF (fixture sources are 7-bit ASCII, CRLF).</summary>
function Src(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + CRLF;  // dl:ok concat-in-loop@cde3 -- REVIEWED 2026-12-23 INTFP24: test helper joins a handful of fixture lines
end;

/// <summary>The rows of RULE_UU / RULE_MV in a lint --json document (a bare array); pOk is False when it does not parse.</summary>
function ParseRows(const pJson: string; out pOk: Boolean): TArray<TUuRow>;
begin
  Result:= nil;
  pOk:= False;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  if V = nil then
    Exit;
  try
    if V is not TJSONArray then
      Exit;
    pOk:= True;
    for var E: TJSONValue in TJSONArray(V) do
    begin
      if E is not TJSONObject then
        Continue;
      var O: TJSONObject:= TJSONObject(E);
      var R: TUuRow:= Default(TUuRow);
      R.Rule:= O.GetValue<string>('rule', '');
      if (R.Rule <> RULE_UU) and (R.Rule <> RULE_MV) then
        Continue;
      R.FileName:= TPath.GetFileName(O.GetValue<string>('file_path', ''));
      R.Message:= O.GetValue<string>('message', '');
      R.HasField:= O.GetValue('certainty') <> nil;
      R.Certainty:= O.GetValue<string>('certainty', '');
      Result:= Result + [R];
    end;
  finally
    V.Free;
  end;
end;

/// <summary>The row of pRule in pFile whose message names unit pUnit ('<pUnit>' quoted for unused-unit-in-uses, the
/// leading name for uses-movable); pFound False when there is none.</summary>
function RowOf(const pRows: TArray<TUuRow>; const pRule, pFile, pUnit: string; out pFound: Boolean): TUuRow;
begin
  Result:= Default(TUuRow);
  pFound:= False;
  for var R: TUuRow in pRows do
    if (R.Rule = pRule) and SameText(R.FileName, pFile) and
       (R.Message.Contains('''' + pUnit + '''') or R.Message.StartsWith(pUnit + ' ')) then
    begin
      pFound:= True;
      Exit(R);
    end;
end;

/// <summary>True when the row exists, is 'possible', and its message names the reason code and (when given) the evidence.</summary>
function IsPossible(const pRows: TArray<TUuRow>; const pRule, pFile, pUnit, pCode, pEvidence: string): Boolean;
var
  Found: Boolean;
begin
  var R: TUuRow:= RowOf(pRows, pRule, pFile, pUnit, Found);
  Result:= Found and (R.Certainty = 'possible') and R.Message.Contains('(' + pCode) and  // dl:ok boolean-expression-complexity@e800 -- REVIEWED 2026-12-23 INTFP24: test predicate, the facts of one expected finding
    ((pEvidence = '') or R.Message.Contains(pEvidence)) and not R.Message.Contains('VERIFY BEFORE REMOVING');
end;

/// <summary>True when the row exists and is 'certain' (no POSSIBLE text).</summary>
function IsCertain(const pRows: TArray<TUuRow>; const pRule, pFile, pUnit: string): Boolean;
var
  Found: Boolean;
begin
  var R: TUuRow:= RowOf(pRows, pRule, pFile, pUnit, Found);
  Result:= Found and (R.Certainty = 'certain') and not R.Message.Contains('POSSIBLE');
end;

/// <summary>The uses list of the section that starts at pKeyword ('interface' or 'implementation') in pText, lowercased,
/// up to the first ';' after its 'uses'; '' when the section has no uses clause.</summary>
function UsesOf(const pText, pKeyword: string): string;
begin
  Result:= '';
  var Low: string:= pText.ToLower;
  var At: Integer:= Low.IndexOf(CRLF + pKeyword + CRLF);
  if At < 0 then
    Exit;
  var U: Integer:= Low.IndexOf('uses', At);
  var Stop: Integer:= if pKeyword = 'interface' then Low.IndexOf(CRLF + 'implementation' + CRLF, At) else Low.Length;
  if (U < 0) or ((Stop >= 0) and (U > Stop)) then
    Exit;
  var Semi: Integer:= Low.IndexOf(';', U);
  if Semi > U then
    Result:= Low.Substring(U, Semi - U);
end;

/// <summary>True when pList (from UsesOf) names unit pUnit as a whole word.</summary>
function Lists(const pList, pUnit: string): Boolean;
begin
  Result:= False;
  for var P: string in pList.Replace('uses', ' ').Replace(CRLF, ' ').Split([',', ' '], TStringSplitOptions.ExcludeEmpty) do
    if SameText(P.Trim, pUnit) then
      Exit(True);
end;

procedure TDLTV240unusedunit24CertaintyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240unusedunit24');
  try
    { the sink every effect lands in; used directly by nothing but the effect units }
    Fx.Put('prj\uSink.pas', Src(['unit uSink;', '', 'interface', '', 'var', '  GSinkCount: Integer;', '',
      'procedure DoIt;', 'procedure RegisterClass(const pName: string);', '', 'implementation', '', 'procedure DoIt;',
      'begin', '  Inc(GSinkCount);', 'end;', '', 'procedure RegisterClass(const pName: string);', 'begin',
      '  Inc(GSinkCount);', 'end;', '', 'end.']));
    { check 1: init calls into ANOTHER unit -> possible init-effect }
    Fx.Put('prj\uInitCalls.pas', Src(['unit uInitCalls;', '', 'interface', '', 'procedure InitCallsExport;', '',
      'implementation', '', 'uses', '  uSink;', '', 'procedure InitCallsExport;', 'begin', 'end;', '', 'initialization',
      '  DoIt;', '', 'end.']));
    { check 1: init + finalization touching only its own variable -> certain }
    Fx.Put('prj\uIdleFin.pas', Src(['unit uIdleFin;', '', 'interface', '', 'var', '  GFlag: Boolean;', '',
      'procedure IdleFinExport;', '', 'implementation', '', 'procedure IdleFinExport;', 'begin', 'end;', '',
      'initialization', '  GFlag := False;', '', 'finalization', '  GFlag := True;', '', 'end.']));
    { check 1: class constructor touching only its own class var -> certain (today: never reported) }
    Fx.Put('prj\uCtorOwn.pas', Src(['unit uCtorOwn;', '', 'interface', '', 'type', '  TOwn = class', '  public',
      '    class var FCount: Integer;', '    class constructor Create;', '  end;', '', 'implementation', '',
      'class constructor TOwn.Create;', 'begin', '  FCount := 0;', 'end;', '', 'end.']));
    { check 1: class constructor calling another unit -> possible init-effect (today: never reported) }
    Fx.Put('prj\uCtorCalls.pas', Src(['unit uCtorCalls;', '', 'interface', '', 'type', '  TCalls = class', '  public',
      '    class constructor Create;', '  end;', '', 'implementation', '', 'uses', '  uSink;', '',
      'class constructor TCalls.Create;', 'begin', '  DoIt;', 'end;', '', 'end.']));
    { check 2: registration call, not anchored -> possible registration }
    Fx.Put('prj\uRegCls.pas', Src(['unit uRegCls;', '', 'interface', '', 'procedure RegClsExport;', '',
      'implementation', '', 'uses', '  uSink;', '', 'procedure RegClsExport;', 'begin', 'end;', '', 'initialization',
      '  RegisterClass(''TFoo'');', '', 'end.']));
    { check 2 + gate: the same body, but uUser really uses it -> anchored -> certain }
    Fx.Put('prj\uRegAnch.pas', Src(['unit uRegAnch;', '', 'interface', '', 'procedure RegAnchExport;', '',
      'implementation', '', 'uses', '  uSink;', '', 'procedure RegAnchExport;', 'begin', 'end;', '', 'initialization',
      '  RegisterClass(''TBar'');', '', 'end.']));
    Fx.Put('prj\uUser.pas', Src(['unit uUser;', '', 'interface', '', 'procedure UserRun;', '', 'implementation', '',
      'uses', '  uRegAnch;', '', 'procedure UserRun;', 'begin', '  RegAnchExport;', 'end;', '', 'end.']));
    { check 3: TWidget is streamed by uOther.dfm, which declares no field of it -> possible dfm-streamed }
    Fx.Put('prj\uWidget.pas', Src(['unit uWidget;', '', 'interface', '', 'type', '  TWidget = class(TObject)',
      '  end;', '', 'implementation', '', 'end.']));
    Fx.Put('prj\uWidget2.pas', Src(['unit uWidget2;', '', 'interface', '', 'type', '  TWidget2 = class(TObject)',
      '  end;', '', 'implementation', '', 'end.']));
    Fx.Put('prj\uOther.pas', Src(['unit uOther;', '', 'interface', '', 'type', '  TOther = class(TObject)', '  end;',
      '', 'implementation', '', '{$R *.dfm}', '', 'end.']));
    Fx.Put('prj\uOther.dfm', Src(['object Other: TOther', '  Left = 0', '  Top = 0', '  object W1: TWidget',
      '  end', 'end']));
    { check 6: CondFunc is named only inside an inactive branch of the host }
    Fx.Put('prj\uCond.pas', Src(['unit uCond;', '', 'interface', '', 'procedure CondFunc;', '', 'implementation', '',
      'procedure CondFunc;', 'begin', 'end;', '', 'end.']));
    Fx.Put('prj\uCond2.pas', Src(['unit uCond2;', '', 'interface', '', 'procedure Cond2Func;', '', 'implementation',
      '', 'procedure Cond2Func;', 'begin', 'end;', '', 'end.']));
    // check 7: a resource directive (R) is linked by the unit
    Fx.Put('prj\uRes.pas', Src(['unit uRes;', '', 'interface', '', 'procedure ResExport;', '', 'implementation', '',
      '{$R uRes.res}', '', 'procedure ResExport;', 'begin', 'end;', '', 'end.']));
    Fx.Put('prj\uNoRes.pas', Src(['unit uNoRes;', '', 'interface', '', 'procedure NoResExport;', '', 'implementation',
      '', 'procedure NoResExport;', 'begin', 'end;', '', 'end.']));
    { the unused-unit host: references nothing from any listed unit; its only code sits in an inactive branch. One
      entry per line: the fixer removes at most one entry per line per run (a clash waits for the next run). }
    Fx.Put('prj\uHostU.pas', Src(['unit uHostU;', '', 'interface', '', 'uses', '  uInitCalls,', '  uIdleFin,', '  uCtorOwn,',
      '  uCtorCalls,', '  uRegCls,', '  uRegAnch,', '  uWidget,', '  uWidget2,', '  uCond,', '  uCond2,', '  uRes,', '  uNoRes;', '', 'procedure HostRun;',
      '', 'implementation', '', 'procedure HostRun;', 'begin', '{$IFDEF DL_NEVER_DEFINED}', '  CondFunc;', '{$ENDIF}',
      'end;', '', 'end.']));
    { check 8 (init-order): a host WITH its own initialization lists the anchored effect unit }
    Fx.Put('prj\uHostInit.pas', Src(['unit uHostInit;', '', 'interface', '', 'uses', '  uRegAnch;', '',
      'var', '  GHostReady: Boolean;', '', 'implementation', '', 'initialization', '  GHostReady := True;', '',
      'end.']));
    { checks 4 + 5 for uses-movable: uInterp is an interposer named in the host's interface; uShA shadows Fmt }
    Fx.Put('prj\uBase.pas', Src(['unit uBase;', '', 'interface', '', 'type', '  TPanelX = class(TObject)', '  end;',
      '', 'implementation', '', 'end.']));
    Fx.Put('prj\uInterp.pas', Src(['unit uInterp;', '', 'interface', '', 'uses', '  uBase;', '', 'type',
      '  TPanelX = class(uBase.TPanelX)', '  end;', '', 'procedure InterpHelper;', '', 'implementation', '',
      'procedure InterpHelper;', 'begin', 'end;', '', 'end.']));
    Fx.Put('prj\uShA.pas', Src(['unit uShA;', '', 'interface', '', 'function Fmt: string;', 'procedure ShAOther;', '',
      'implementation', '', 'function Fmt: string;', 'begin', '  Result := ''a'';', 'end;', '', 'procedure ShAOther;',
      'begin', 'end;', '', 'end.']));
    Fx.Put('prj\uShB.pas', Src(['unit uShB;', '', 'interface', '', 'type', '  TShB = class(TObject)', '  end;', '',
      'function Fmt: string;', '', 'implementation', '', 'function Fmt: string;', 'begin', '  Result := ''b'';', 'end;',
      '', 'end.']));
    Fx.Put('prj\uPlainM.pas', Src(['unit uPlainM;', '', 'interface', '', 'procedure PlainHelper;', '',
      'implementation', '', 'procedure PlainHelper;', 'begin', 'end;', '', 'end.']));
    Fx.Put('prj\uHostM.pas', Src(['unit uHostM;', '', 'interface', '', 'uses', '  uInterp, uBase, uShA, uShB, uPlainM;',
      '', 'type', '  THolder = class(TObject)', '  public', '    P: TPanelX;', '    S: TShB;', '  end;', '',
      'procedure HostMRun;', '', 'implementation', '', 'procedure HostMRun;', 'var', '  X: string;', 'begin',
      '  InterpHelper;', '  X := Fmt;', '  ShAOther;', '  PlainHelper;', 'end;', '', 'end.']));
    { check 5, members: a bare name bound to a member (through with, or of the own class) is found before any unit, so
      no position in the uses clause rebinds it. uHelpM is the control: the helper of uHelpN wins today because it comes
      later; with uHelpM moved down, the helper of uHelpM would win. }
    Fx.Put('prj\uPen.pas', Src(['unit uPen;', '', 'interface', '', 'type', '  TPenX = class(TObject)', '  public',
      '    function InkWidth: Integer;', '  end;', '', 'implementation', '', 'function TPenX.InkWidth: Integer;', 'begin',
      '  Result := 1;', 'end;', '', 'end.']));
    Fx.Put('prj\uMemA.pas', Src(['unit uMemA;', '', 'interface', '', 'function InkWidth: Integer;', 'procedure MemAOther;',
      '', 'implementation', '', 'function InkWidth: Integer;', 'begin', '  Result := 2;', 'end;', '',
      'procedure MemAOther;', 'begin', 'end;', '', 'end.']));
    Fx.Put('prj\uMemB.pas', Src(['unit uMemB;', '', 'interface', '', 'function OwnStep: Integer;', 'procedure MemBOther;',
      '', 'implementation', '', 'function OwnStep: Integer;', 'begin', '  Result := 2;', 'end;', '',
      'procedure MemBOther;', 'begin', 'end;', '', 'end.']));
    Fx.Put('prj\uHelpM.pas', Src(['unit uHelpM;', '', 'interface', '', 'uses', '  uPen;', '', 'type',
      '  TPenHelp = class helper for TPenX', '    function InkWidth: Integer;', '  end;', '', 'procedure HelpOther;', '',
      'implementation', '', 'function TPenHelp.InkWidth: Integer;', 'begin', '  Result := 3;', 'end;', '',
      'procedure HelpOther;', 'begin', 'end;', '', 'end.']));
    Fx.Put('prj\uHelpN.pas', Src(['unit uHelpN;', '', 'interface', '', 'uses', '  uPen;', '', 'type',
      '  TPenHelpN = class helper for TPenX', '    function InkWidth: Integer;', '  end;', '', 'implementation', '',
      'function TPenHelpN.InkWidth: Integer;', 'begin', '  Result := 5;', 'end;', '', 'end.']));
    Fx.Put('prj\uHostW.pas', Src(['unit uHostW;', '', 'interface', '', 'uses', '  uHelpM, uHelpN, uMemA, uMemB, uPen;', '',
      'type', '  THostW = class(TObject)', '  public', '    FPen: TPenX;', '    function OwnStep: Integer;',
      '    procedure Run;', '  end;', '', 'implementation', '', 'function THostW.OwnStep: Integer;', 'begin',
      '  Result := 4;', 'end;', '', 'procedure THostW.Run;', 'var', '  N: Integer;', 'begin', '  with FPen do',
      '    N := InkWidth;', '  N := OwnStep;', '  MemAOther;', '  MemBOther;', '  HelpOther;', 'end;', '', 'end.']));

    var Db: string:= Fx.P('prj.sqlite');
    TT3.Go(Fx, ['index', Fx.P('prj'), '--db', TT4fDb.Guard(Db)]);
    var Ok: Boolean;
    var Rows: TArray<TUuRow>:= ParseRows(TT3.Go(Fx, ['lint-all', '--db', TT4fDb.Guard(Db), '--rule',
      RULE_UU + ',' + RULE_MV, '--json']).StdOut, Ok);
    var NUu: Integer:= 0;
    var NMv: Integer:= 0;
    var AllField: Boolean:= True;
    for var R: TUuRow in Rows do
    begin
      if R.Rule = RULE_UU then Inc(NUu) else Inc(NMv);
      AllField:= AllField and R.HasField;
    end;
    FRec.Add('json_parsed', Ok and (NUu > 0) and (NMv > 0), Format('ok=%s uu=%d mv=%d', [BoolToStr(Ok, True), NUu, NMv]));
    FRec.Add('certainty_on_every_row', (Length(Rows) > 0) and AllField);
    FRec.Add('c1_init_effect_possible', IsPossible(Rows, RULE_UU, 'uHostU.pas', 'uInitCalls', 'init-effect', 'DoIt'));
    FRec.Add('c1_fin_own_only_certain', IsCertain(Rows, RULE_UU, 'uHostU.pas', 'uIdleFin'));
    FRec.Add('c1_ctor_own_only_certain', IsCertain(Rows, RULE_UU, 'uHostU.pas', 'uCtorOwn'));
    FRec.Add('c1_ctor_effect_possible', IsPossible(Rows, RULE_UU, 'uHostU.pas', 'uCtorCalls', 'init-effect', 'DoIt'));
    FRec.Add('c2_registration_possible', IsPossible(Rows, RULE_UU, 'uHostU.pas', 'uRegCls', 'registration', 'RegisterClass'));
    FRec.Add('c2_anchored_certain', IsCertain(Rows, RULE_UU, 'uHostU.pas', 'uRegAnch'));
    FRec.Add('c8_init_order_possible', IsPossible(Rows, RULE_UU, 'uHostInit.pas', 'uRegAnch', 'init-order', ''));
    FRec.Add('c3_dfm_possible', IsPossible(Rows, RULE_UU, 'uHostU.pas', 'uWidget', 'dfm-streamed', 'TWidget'));
    FRec.Add('c3_ctl_certain', IsCertain(Rows, RULE_UU, 'uHostU.pas', 'uWidget2'));
    FRec.Add('c6_inactive_possible', IsPossible(Rows, RULE_UU, 'uHostU.pas', 'uCond', 'inactive-branch', ''));
    FRec.Add('c6_ctl_certain', IsCertain(Rows, RULE_UU, 'uHostU.pas', 'uCond2'));
    FRec.Add('c7_resource_possible', IsPossible(Rows, RULE_UU, 'uHostU.pas', 'uRes', 'resource', ''));
    FRec.Add('c7_ctl_certain', IsCertain(Rows, RULE_UU, 'uHostU.pas', 'uNoRes'));
    FRec.Add('m4_interposer_possible', IsPossible(Rows, RULE_MV, 'uHostM.pas', 'uInterp', 'interposer', 'TPanelX'));
    FRec.Add('m5_shadow_possible', IsPossible(Rows, RULE_MV, 'uHostM.pas', 'uShA', 'shadowing', 'Fmt'));
    FRec.Add('m5_member_in_with_certain', IsCertain(Rows, RULE_MV, 'uHostW.pas', 'uMemA'));
    FRec.Add('m5_member_of_self_certain', IsCertain(Rows, RULE_MV, 'uHostW.pas', 'uMemB'));
    FRec.Add('m5_helper_member_possible', IsPossible(Rows, RULE_MV, 'uHostW.pas', 'uHelpM', 'shadowing', 'InkWidth'));
    FRec.Add('m_ctl_certain', IsCertain(Rows, RULE_MV, 'uHostM.pas', 'uPlainM'));

    { the fixers: certain goes, possible stays }
    TT3.Go(Fx, ['lint-all', '--db', TT4fDb.Guard(Db), '--fix', '--fix-rule', RULE_UU, '--apply', '--no-compile-gate',
      '--no-backup']);
    var HostU: string:= UsesOf(TFile.ReadAllText(Fx.P('prj\uHostU.pas')), 'interface');
    FRec.Add('fix_keeps_possible', (HostU <> '') and Lists(HostU, 'uInitCalls') and Lists(HostU, 'uCtorCalls') and  // dl:ok boolean-expression-complexity@90f3 -- REVIEWED 2026-12-23 INTFP24: test assertion, the five facts of one recorded check
      Lists(HostU, 'uRegCls') and Lists(HostU, 'uWidget') and Lists(HostU, 'uCond') and Lists(HostU, 'uRes'), HostU);
    FRec.Add('fix_removed_some', (HostU <> '') and not Lists(HostU, 'uWidget2') and not Lists(HostU, 'uCond2') and
      not Lists(HostU, 'uNoRes'), HostU);
    TT3.Go(Fx, ['lint-all', '--db', TT4fDb.Guard(Db), '--fix', '--fix-rule', RULE_MV, '--apply', '--no-compile-gate',
      '--no-backup']);
    var TextM: string:= TFile.ReadAllText(Fx.P('prj\uHostM.pas'));
    var IntfM: string:= UsesOf(TextM, 'interface');
    var ImplM: string:= UsesOf(TextM, 'implementation');
    FRec.Add('mfix_keeps_possible', Lists(ImplM, 'uPlainM') and not Lists(IntfM, 'uPlainM') and Lists(IntfM, 'uInterp')
      and Lists(IntfM, 'uShA'), 'intf=' + IntfM + ' impl=' + ImplM);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240unusedunit24CertaintyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240unusedunit24CertaintyTest.V240unusedunit24Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240unusedunit24Check', IDS);
  TDUnitX.RegisterTestFixture(TDLTV240unusedunit24CertaintyTest);

end.
