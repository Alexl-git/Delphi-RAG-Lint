unit DLT.T4e5.ConvertLinkClassScope;

/// <summary>Twin of run_convert_link_class_scope.ps1: a #convert block's From / To class is resolved through the same scope as pas_uses[] (FMX vs Vcl TLabel, nested classes never declarers, qualified names exact, inference from form file / project framework / .dfm properties with a warning, still-ambiguous names REFUSED with ready-to-paste qualified lines, convert-validate and convert-reemit refuse an ambiguous bare name).</summary>
/// <remarks>27 runner checks -> 27 tests, 1:1 (one test per Check of the runner, ids in the runner's order). Fixture libraries (FMX.StdCtrls, Vcl.StdCtrls, LibNest, LibSolo, Vcl.TwinA / TwinB), the app units with .dfm forms, app2 with a VCL Q.dproj and the rule books are written into scratch; three scratch DBs (lib, app, app2) are indexed there. No compiler is involved (convert-apply / convert-validate / convert-reemit read the DBs). Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_link_class_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5ConvertLinkClassScopeTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ConvertLinkClassScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e5.Common;

const
  KEYS: array[0..26] of string = (
  'P0',
  'A1',
  'A2',
  'A3',
  'Q1',
  'Q2',
  'Q3',
  'Q4',
  'F1',
  'F2',
  'G1',
  'G1B',
  'G2',
  'G2B',
  'I1',
  'I2',
  'I3',
  'I4',
  'I5',
  'K',
  'G3',
  'G4',
  'G4B',
  'G5',
  'N1',
  'N2',
  'N2B');
  CHECKS: array[0..26] of string = (
  'P0 premise: FMX.StdCtrls.TLabel and the NESTED TLabel / TSolo are indexed before the classes a guess must not replace',
  'A1 bare #convert TLabel -> TSolo in a Vcl.StdCtrls unit: the VCL-only path WordWrap validates (and the bare To is LibSolo.TSolo, not the nested one)',
  'A2 ... and the FMX-only path FmxOnly is REJECTED there',
  'A3 positive control: the same bare book in an FMX.StdCtrls unit validates FmxOnly',
  'Q1 #convert FMX.StdCtrls.TLabel (in a Vcl unit): FmxOnly validates',
  'Q2 ... and the VCL-only WordWrap is REJECTED',
  'Q3 convert-validate --from FMX.StdCtrls.TLabel: FmxOnly validates (OK)',
  'Q4 convert-validate --from FMX.StdCtrls.TLabel: WordWrap rejected',
  'F1 no .dproj, ambiguous bare TLabel, a .dfm form: inferred Vcl.StdCtrls.TLabel from the form file, converts, exit 0',
  'F2 ... the convert-class-inferred WARNING names the form-file evidence',
  'G1 convert-apply, two VCL declarers of TTwin, no uses / framework / .dfm-property evidence: REFUSED -- line, text, both candidates with why, what to do',
  'G1b ... text: the qualified lines are printed ready to paste, then the alternative',
  'G2 ... JSON: ok=false, refused=true, the reason names the candidates',
  'G2b ... JSON qualify_fixes[] is EXACTLY one refused fix with both suggestions (replacement, candidate, why, alternative)',
  'I1 (a) project framework: Q.dproj says VCL -- the bare TLabel converts as Vcl.StdCtrls.TLabel (WordWrap validates), exit 0',
  'I2 ... a WARNING names the inference and the line to paste; items[] kind convert-class-inferred',
  'I3 (b) .dfm evidence: Twin1 streams AOnly, which only Vcl.TwinA.TTwin declares -- inferred, converts, exit 0',
  'I4 POSITIVE CONTROL: a qualified #convert -- no inference warning, no refusal, qualify_fixes [] (present)',
  'I5 POSITIVE CONTROL: a bare #convert the unit''s uses settle -- no inference, qualify_fixes []',
  'K info --json: capabilities.convert_qualify_fix is true',
  'G3 convert-validate --from TLabel (no unit, bare book): refuses, exit 1, both candidates named, asks to qualify; never OK',
  'G4 convert-validate --from TLabel with a book that says #convert Vcl.StdCtrls.TLabel: the book''s qualification settles it -- OK',
  'G4b ... and it is a REAL check, not a parse-only pass: the FMX-only FmxOnly is rejected under the same --from TLabel',
  'G5 convert-reemit --from TLabel (bare, ambiguous): refuses, exit 1, candidates named',
  'N1 bare To TSolo is LibSolo.TSolo, never LibNest.TNestHost.TSolo: the nested-only NestFlag is REJECTED',
  'N2 convert-validate --to TSolo (bare): the lone UNIT-LEVEL TSolo, Wrap validates -- OK',
  'N2b ... a REAL check: the nested TSolo''s NestFlag is rejected under --to TSolo');

type
  TRun = record
    Code: Integer;
    Out: string;
    J: TJSONValue;
  end;

function JV(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if (V <> nil) and (V is not TJSONNull) then
    Result:= V.Value;
end;

function Norm(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
end;

procedure Lib(pFx: TC4Fx; const pName: string; const pClasses: array of string);
begin
  var Lines: TArray<string>:= ['unit ' + pName + ';', '', 'interface', '', 'type'];
  for var C: string in pClasses do
    Lines:= Lines + [C];
  Lines:= Lines + ['', 'implementation', '', 'end.'];
  pFx.Put('lib\' + pName + '.pas', TT5.L(Lines));
end;

procedure Form(pFx: TC4Fx; const pName, pUses: string);
begin
  pFx.Put('app\' + pName + '.pas', TT5.L(['unit ' + pName + ';', '', 'interface', '', 'uses', '  ' + pUses + ';', '', 'type', '  T' + pName + ' = class', '    Label1: TLabel;', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.']));
  pFx.Put('app\' + pName + '.dfm', TT5.L(['object ' + pName + ': T' + pName, '  object Label1: TLabel', '  end', 'end']));
end;

procedure Twin(pFx: TC4Fx; const pUnit, pProp: string);
begin
  pFx.Put('lib\Vcl.Twin' + pUnit + '.pas', TT5.L(['unit Vcl.Twin' + pUnit + ';', '', 'interface', '', 'type', '  TTwin = class', '  private', '    F' + pProp + ': Boolean;', '  published',
    '    property ' + pProp + ': Boolean read F' + pProp + ' write F' + pProp + ';', '  end;', '', 'implementation', '', 'end.']));
end;

function Rules(pFx: TC4Fx; const pName: string; const pLines: array of string): string;
begin
  pFx.Put(pName, TT5.L(pLines));
  Result:= pFx.P(pName);
end;

function Apply(pFx: TC4Fx; const pUnit, pRules: string; pJson: Boolean; const pApp: string = 'app'): TRun;  // dl:ok boolean-flag-parameter@5b1b -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var A: TArray<string>:= ['convert-apply', '--unit', pFx.P(pApp + '\' + pUnit + '.pas'), '--rules', pFx.P(pRules), '--db', pFx.P(pApp + '.sqlite'), '--db', pFx.P('lib.sqlite')];
  if pJson then
    A:= A + ['--format', 'json'];
  var R: TDLProcResult:= TT3.Go(pFx, A);
  Result.Code:= R.ExitCode;
  Result.Out:= Norm(if pJson then R.StdOut else R.Both);
  Result.J:= (if pJson then TT5.Json(R.StdOut) else nil);
end;

function Validate(pFx: TC4Fx; const pRules, pFrom, pTo: string): TRun;
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['convert-validate', '--rules', pFx.P(pRules), '--from', pFrom, '--to', pTo, '--db', pFx.P('lib.sqlite')]);
  Result.Code:= R.ExitCode;
  Result.Out:= Norm(R.Both);
  Result.J:= nil;
end;

function ItemsWith(pJ: TJSONValue; const pText: string; pLine: Integer): Integer;
begin
  Result:= 0;
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('items'));
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if (C4Str(E, 'kind') = 'convert-class-inferred') and (C4Str(E, 'text') = pText) and ((pLine = 0) or (C4Int(E, 'rule_line') = pLine)) then
        Inc(Result);
end;

function WarnHas(pJ: TJSONValue; const pText: string): Boolean;
begin
  Result:= False;
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('warnings'));
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if SameText(E.Value, pText) then
        Exit(True);
end;

function FixCount(pJ: TJSONValue): Integer;
begin
  Result:= -1;
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('qualify_fixes'));
  if A is TJSONArray then
    Result:= TJSONArray(A).Count;
end;

function NoBad(const pOut: string): Boolean;
begin
  Result:= not C4Rx(pOut, 'not found|REFUSED|failed validation');
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5ConvertLinkClassScopeTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5ConvertLinkClassScopeTest.SetupFixture;  // dl:ok cognitive-complexity@0d74, cyclomatic-complexity@0d74 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5linkclass');
  try
    Lib(Fx, 'FMX.StdCtrls', ['  TLabel = class', '  private', '    FFmxOnly: Boolean;', '  published', '    property FmxOnly: Boolean read FFmxOnly write FFmxOnly;', '  end;']);
    Lib(Fx, 'LibNest', ['  TNestHost = class', '  public', '    type', '      TLabel = class', '      private', '        FNestOnly: Boolean;', '      published', '        property NestOnly: Boolean read FNestOnly write FNestOnly;', '      end;',
      '      TSolo = class', '      private', '        FNestFlag: Boolean;', '      published', '        property NestFlag: Boolean read FNestFlag write FNestFlag;', '      end;', '  end;']);
    Lib(Fx, 'LibSolo', ['  TSolo = class', '  private', '    FWrap: Boolean;', '  published', '    property Wrap: Boolean read FWrap write FWrap;', '  end;']);
    Lib(Fx, 'Vcl.StdCtrls', ['  TTextLayout = (tlTop, tlCenter, tlBottom);', '', '  TLabel = class', '  private', '    FLayout: TTextLayout;', '    FWordWrap: Boolean;', '  published',
      '    property Layout: TTextLayout read FLayout write FLayout;', '    property WordWrap: Boolean read FWordWrap write FWordWrap;', '  end;']);
    Form(Fx, 'UVcl', 'Vcl.StdCtrls');
    Form(Fx, 'UFmx', 'FMX.StdCtrls');
    Form(Fx, 'UNone', 'LibSolo');
    Twin(Fx, 'A', 'AOnly');
    Twin(Fx, 'B', 'BOnly');
    for var U: string in ['UTwin', 'UTwinP'] do
      Fx.Put('app\' + U + '.pas', TT5.L(['unit ' + U + ';', '', 'interface', '', 'uses', '  LibSolo;', '', 'type', '  T' + U + ' = class', '    Twin1: TTwin;', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.']));
    Fx.Put('app\UTwin.dfm', TT5.L(['object UTwin: TUTwin', '  object Twin1: TTwin', '  end', 'end']));
    Fx.Put('app\UTwinP.dfm', TT5.L(['object UTwinP: TUTwinP', '  object Twin1: TTwin', '    AOnly = True', '  end', 'end']));
    Fx.Put('app\P.dpr', TT5.L(['program P;', '', 'uses', '  UVcl, UFmx, UNone, UTwin, UTwinP;', '', 'begin', 'end.']));
    Rules(Fx, 'twin.rules', ['#convert TTwin -> TSolo', '#link Wrap <- AOnly']);
    Fx.Put('app2\W.pas', TT5.L(['unit W;', '', 'interface', '', 'uses', '  LibSolo;', '', 'type', '  TW = class', '    Label1: TLabel;', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.']));
    Fx.Put('app2\W.dfm', TT5.L(['object W: TW', '  object Label1: TLabel', '  end', 'end']));
    Fx.Put('app2\Q.dpr', TT5.L(['program Q;', '', 'uses', '  W;', '', 'begin', 'end.']));
    Fx.Put('app2\Q.dproj', TT5.L(['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '  <PropertyGroup>', '    <FrameworkType>VCL</FrameworkType>', '    <MainSource>Q.dpr</MainSource>', '  </PropertyGroup>', '</Project>']));
    Rules(Fx, 'bare_vcl.rules', ['#convert TLabel -> TSolo', '#link Wrap <- WordWrap']);
    Rules(Fx, 'bare_fmx.rules', ['#convert TLabel -> TSolo', '#link Wrap <- FmxOnly']);
    Rules(Fx, 'q_fmx_ok.rules', ['#convert FMX.StdCtrls.TLabel -> LibSolo.TSolo', '#link Wrap <- FmxOnly']);
    Rules(Fx, 'q_fmx_bad.rules', ['#convert FMX.StdCtrls.TLabel -> LibSolo.TSolo', '#link Wrap <- WordWrap']);
    Rules(Fx, 'q_vcl.rules', ['#convert Vcl.StdCtrls.TLabel -> LibSolo.TSolo', '#link Wrap <- WordWrap']);
    Rules(Fx, 'nest.rules', ['#convert Vcl.StdCtrls.TLabel -> TSolo', '#link NestFlag <- WordWrap']);
    Rules(Fx, 'q_vcl_bad.rules', ['#convert Vcl.StdCtrls.TLabel -> LibSolo.TSolo', '#link Wrap <- FmxOnly']);
    TT5.Both(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite')]);
    TT5.Both(Fx, ['index', '--project', Fx.P('app\P.dpr'), '--db', Fx.P('app.sqlite')]);
    TT5.Both(Fx, ['index', '--project', Fx.P('app2\Q.dpr'), '--db', Fx.P('app2.sqlite')]);
    var C0: string:= TT3.Go(Fx, ['sql', '--db', Fx.P('lib.sqlite'), '--query', 'select qualified_name from symbols where kind = ''class'' and name in (''TLabel'',''TSolo'') order by id']).StdOut;
    Chk('P0', C4Rx(C0, 'FMX\.StdCtrls\.TLabel[\s\S]*LibNest\.TNestHost\.TLabel[\s\S]*LibNest\.TNestHost\.TSolo[\s\S]*LibSolo\.TSolo[\s\S]*Vcl\.StdCtrls\.TLabel'), C0);
    const AMB = 'FMX\.StdCtrls, Vcl\.StdCtrls';
    var R: TRun:= Apply(Fx, 'UVcl', 'bare_vcl.rules', False);
    Chk('A1', (R.Code = 0) and NoBad(R.Out), R.Out);
    R:= Apply(Fx, 'UVcl', 'bare_fmx.rules', False);
    Chk('A2', (R.Code = 1) and C4Rx(R.Out, 'failed validation') and C4Rx(R.Out, '(?m)line 2: .*FmxOnly'), R.Out);
    R:= Apply(Fx, 'UFmx', 'bare_fmx.rules', False);
    Chk('A3', (R.Code = 0) and NoBad(R.Out), R.Out);
    R:= Apply(Fx, 'UVcl', 'q_fmx_ok.rules', False);
    Chk('Q1', (R.Code = 0) and NoBad(R.Out), R.Out);
    R:= Apply(Fx, 'UVcl', 'q_fmx_bad.rules', False);
    Chk('Q2', (R.Code = 1) and C4Rx(R.Out, 'failed validation') and C4Rx(R.Out, '(?m)line 2: .*WordWrap'), R.Out);
    R:= Validate(Fx, 'q_fmx_ok.rules', 'FMX.StdCtrls.TLabel', 'LibSolo.TSolo');
    Chk('Q3', (R.Code = 0) and C4Rx(R.Out, '(?m)^OK\s*$'), R.Out);
    R:= Validate(Fx, 'q_fmx_bad.rules', 'FMX.StdCtrls.TLabel', 'LibSolo.TSolo');
    Chk('Q4', (R.Code = 1) and C4Rx(R.Out, '(?m)^line 2: .*WordWrap'), R.Out);
    R:= Apply(Fx, 'UNone', 'bare_vcl.rules', True);
    try
      Chk('F1', (R.Code = 0) and (FixCount(R.J) = 1) and (JV(R.J, 'qualify_fixes[0].outcome') = 'inferred') and (JV(R.J, 'qualify_fixes[0].chosen') = 'Vcl.StdCtrls.TLabel') and  // dl:ok boolean-expression-complexity@830b -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        (JV(R.J, 'qualify_fixes[0].inference') = 'the form file UNone.dfm (VCL)') and (JV(R.J, 'qualify_fixes[0].suggestions[1].candidate') = 'FMX.StdCtrls.TLabel') and
        (JV(R.J, 'qualify_fixes[0].suggestions[1].why') = 'form-file mismatch: UNone.dfm is a VCL form'), R.Out);
      var Want: string:= '#convert TLabel resolved to Vcl.StdCtrls.TLabel (line 1): inferred from the form file UNone.dfm (VCL); qualify the line to silence this: #convert Vcl.StdCtrls.TLabel -> TSolo';
      Chk('F2', WarnHas(R.J, Want) and (ItemsWith(R.J, Want, 0) = 1), R.Out);
    finally
      R.J.Free;
    end;
    R:= Apply(Fx, 'UTwin', 'twin.rules', False);
    Chk('G1', (R.Code = 1) and C4Rx(R.Out, '(?m)^REFUSED: #convert TTwin -> TSolo \(line 1\): the bare name TTwin is ambiguous in this unit''s scope -- candidates ' +
      'Vcl\.TwinA\.TTwin \(not in the unit''s uses\), Vcl\.TwinB\.TTwin \(not in the unit''s uses\) -- qualify the #convert line'), R.Out);
    Chk('G1B', C4Rx(R.Out, '(?m)^    #convert Vcl\.TwinA\.TTwin -> TSolo    \{ not in the unit''s uses \}\s*$') and C4Rx(R.Out, '(?m)^    #convert Vcl\.TwinB\.TTwin -> TSolo    \{ not in the unit''s uses \}\s*$') and
      C4Rx(R.Out, '(?m)^  or: add Vcl\.TwinA to the unit''s uses\s*$'), R.Out);
    R:= Apply(Fx, 'UTwin', 'twin.rules', True);
    try
      Chk('G2', (R.Code = 1) and (R.J <> nil) and (JV(R.J, 'ok') = 'false') and (JV(R.J, 'refused') = 'true') and C4Rx(JV(R.J, 'reason'), 'Vcl\.TwinA\.TTwin.*Vcl\.TwinB\.TTwin'), R.Out);
      var Fix: TJSONValue:= (if R.J = nil then nil else R.J.FindValue('qualify_fixes'));
      var FixOk: Boolean:= (Fix is TJSONArray) and (TJSONArray(Fix).Count = 1) and (TJSONArray(Fix).Items[0] is TJSONObject) and (TJSONObject(TJSONArray(Fix).Items[0]).Count = 9);  // dl:ok magic-literal@d3b4 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      FixOk:= FixOk and (JV(R.J, 'qualify_fixes[0].rule_line') = '1') and (JV(R.J, 'qualify_fixes[0].current') = '#convert TTwin -> TSolo') and (JV(R.J, 'qualify_fixes[0].name') = 'TTwin') and  // dl:ok boolean-expression-complexity@6223 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        (JV(R.J, 'qualify_fixes[0].side') = 'from') and (JV(R.J, 'qualify_fixes[0].outcome') = 'refused') and (JV(R.J, 'qualify_fixes[0].chosen') = '') and (JV(R.J, 'qualify_fixes[0].inference') = '') and
        (JV(R.J, 'qualify_fixes[0].alternative') = 'add Vcl.TwinA to the unit''s uses');
      for var K: Integer:= 0 to 1 do
      begin
        var Ab: string:= (if K = 0 then 'A' else 'B');
        var S: string:= 'qualify_fixes[0].suggestions[' + IntToStr(K) + '].';
        FixOk:= FixOk and (JV(R.J, S + 'replacement') = '#convert Vcl.Twin' + Ab + '.TTwin -> TSolo') and (JV(R.J, S + 'candidate') = 'Vcl.Twin' + Ab + '.TTwin') and
          (JV(R.J, S + 'why') = 'not in the unit''s uses') and (JV(R.J, S + 'alternative') = 'add Vcl.Twin' + Ab + ' to the unit''s uses');
      end;
      FixOk:= FixOk and (JV(R.J, 'qualify_fixes[0].suggestions[2]') = '');
      Chk('G2B', FixOk, R.Out);
    finally
      R.J.Free;
    end;
    R:= Apply(Fx, 'W', 'bare_vcl.rules', True, 'app2');
    try
      Chk('I1', (R.J <> nil) and (JV(R.J, 'ok') = 'true') and (FixCount(R.J) = 1) and (JV(R.J, 'qualify_fixes[0].outcome') = 'inferred') and (JV(R.J, 'qualify_fixes[0].chosen') = 'Vcl.StdCtrls.TLabel') and  // dl:ok boolean-expression-complexity@1f49 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        (JV(R.J, 'qualify_fixes[0].inference') = 'the project framework VCL (Q.dproj)') and (JV(R.J, 'qualify_fixes[0].suggestions[0].replacement') = '#convert Vcl.StdCtrls.TLabel -> TSolo') and
        (JV(R.J, 'qualify_fixes[0].suggestions[1].why') = 'framework mismatch: the project is VCL (Q.dproj)'), R.Out);
      var Want2: string:= '#convert TLabel resolved to Vcl.StdCtrls.TLabel (line 1): inferred from the project framework VCL (Q.dproj); qualify the line to silence this: #convert Vcl.StdCtrls.TLabel -> TSolo';
      Chk('I2', WarnHas(R.J, Want2) and (ItemsWith(R.J, Want2, 1) = 1), R.Out);
    finally
      R.J.Free;
    end;
    R:= Apply(Fx, 'UTwinP', 'twin.rules', True);
    try
      Chk('I3', (R.Code = 0) and (FixCount(R.J) = 1) and (JV(R.J, 'qualify_fixes[0].outcome') = 'inferred') and (JV(R.J, 'qualify_fixes[0].chosen') = 'Vcl.TwinA.TTwin') and  // dl:ok boolean-expression-complexity@acd8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        (JV(R.J, 'qualify_fixes[0].inference') = '.dfm properties AOnly') and (JV(R.J, 'qualify_fixes[0].suggestions[1].candidate') = 'Vcl.TwinB.TTwin') and
        (JV(R.J, 'qualify_fixes[0].suggestions[1].why') = '.dfm property AOnly not declared'), R.Out);
    finally
      R.J.Free;
    end;
    R:= Apply(Fx, 'UVcl', 'q_fmx_ok.rules', True);
    try
      Chk('I4', (R.Code = 0) and (R.J <> nil) and (FixCount(R.J) = 0) and (ItemsWith(R.J, '', 0) = 0) and not C4Rx(R.Out, 'resolved to'), R.Out);
    finally
      R.J.Free;
    end;
    R:= Apply(Fx, 'UVcl', 'bare_vcl.rules', True);
    try
      Chk('I5', (R.Code = 0) and (R.J <> nil) and (FixCount(R.J) = 0), R.Out);
    finally
      R.J.Free;
    end;
    var Info: TJSONValue:= TT5.Json(TT3.Go(Fx, ['info', '--json']).StdOut);
    try
      Chk('K', JV(Info, 'capabilities.convert_qualify_fix') = 'true');
    finally
      Info.Free;
    end;
    R:= Validate(Fx, 'bare_vcl.rules', 'TLabel', 'TSolo');
    Chk('G3', (R.Code = 1) and C4Rx(R.Out, '(?m)^ERROR: --from TLabel is ambiguous.*' + AMB + '.*qualify') and not C4Rx(R.Out, '(?m)^OK'), R.Out);
    R:= Validate(Fx, 'q_vcl.rules', 'TLabel', 'TSolo');
    Chk('G4', (R.Code = 0) and C4Rx(R.Out, '(?m)^OK\s*$'), R.Out);
    R:= Validate(Fx, 'q_vcl_bad.rules', 'TLabel', 'TSolo');
    Chk('G4B', (R.Code = 1) and C4Rx(R.Out, '(?m)^line 2: .*FmxOnly'), R.Out);
    Fx.Put('blk.dfm', TT5.L(['object Label1: TLabel', '  WordWrap = True', 'end']));
    var Re: TDLProcResult:= TT3.Go(Fx, ['convert-reemit', '--from-block', Fx.P('blk.dfm'), '--rules', Fx.P('bare_vcl.rules'), '--from', 'TLabel', '--to', 'TSolo', '--db', Fx.P('lib.sqlite')]);
    Chk('G5', (Re.ExitCode = 1) and C4Rx(Norm(Re.Both), '(?m)^ERROR: --from TLabel is ambiguous.*' + AMB), Re.Both);
    R:= Apply(Fx, 'UVcl', 'nest.rules', False);
    Chk('N1', (R.Code = 1) and C4Rx(R.Out, '(?m)line 2: .*NestFlag'), R.Out);
    R:= Validate(Fx, 'q_vcl.rules', 'Vcl.StdCtrls.TLabel', 'TSolo');
    Chk('N2', (R.Code = 0) and C4Rx(R.Out, '(?m)^OK\s*$'), R.Out);
    R:= Validate(Fx, 'nest.rules', 'Vcl.StdCtrls.TLabel', 'TSolo');
    Chk('N2B', (R.Code = 1) and C4Rx(R.Out, '(?m)^line 2: .*NestFlag'), R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5ConvertLinkClassScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5ConvertLinkClassScopeTest.T1ConvertLinkClassScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1ConvertLinkClassScopeCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5ConvertLinkClassScopeTest);

end.
