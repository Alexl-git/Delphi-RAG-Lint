unit DLT.V250fpfix259.CheckerFp;

/// <summary>2.5 FPFIX25-9: the false-positive shapes of the pure .scm rules, one fixture unit and one console program, each shape
/// with a positive control that must keep firing: empty-conditional (empty begin..end then with else), constant-condition
/// (bare if False toggle), ifthen-both-branches (plain identifier branches), waitfor-result-ignored (WaitFor pacing a loop),
/// is-prefix-not-boolean (Has factory returning a procedural type), inherited-bare (virtual / override),
/// case-magic-numbers (0 / 1 / 2), public-field (data-only class), compiler-magic-comments (quoted TODO),
/// unreadable-literal (Category / colour / Seed), writeln-in-source (console program), outputdebugstring (Trace routine),
/// interface-without-guid (forward declaration), approx-constant (the const that defines Pi), missing-begin-update
/// (non-visual list), application-terminate-in-library and halt-in-library (form descendant), empty-argument-list
/// (F()(ctx)), checks-disabled-directive and undocumented-check-suppression (IDE-written .dpk header).</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none with the rules named (empty-argument-list is
/// default OFF and enabled here). Line numbers are found in the fixture text by marker, so a moved line cannot hide a
/// finding. Category v250fpfix259.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The checker-rule narrowings with positive controls.</summary>
  [TestFixture]
  [Category('v250fpfix259')]
  TDLTV250fpfix259CheckerFpTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs the rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250fpfix259Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON;

function Join(const pLines: array of string): string;
begin
  Result:= '';
  for var S: string in pLines do
    Result:= Result + S + #10;  // dl:ok concat-in-loop@74bd -- REVIEWED 2026-12-23 FPFIX25-9: test helper joins fixture lines
end;

function UnitSrc: string;
begin
  Result:= Join([
    'unit Fp9;',
    '',
    'interface',
    '',
    'uses',
    '  System.SysUtils, System.Classes, System.SyncObjs, System.StrUtils, Winapi.Windows;',
    '',
    'type',
    '  TGateFn = reference to function(AIndex: Integer): Boolean;',
    '  TForm = class(TObject)',
    '  end;',
    '  IFwd = interface;                // IG1',
    '  IFwd = interface                 // IG2',
    '    procedure Go;',
    '  end;',
    '  TDto = class',
    '  public',
    '    DtoA: Integer;                 // PF1',
    '    DtoB: string;',
    '  end;',
    '  TBox = class',
    '  public',
    '    BoxCount: Integer;             // PF2',
    '    procedure Run;',
    '  end;',
    '  TBase = class(TObject)',
    '  public',
    '    constructor Create(A: Integer);',
    '    procedure Paint; virtual;',
    '  end;',
    '  TKid = class(TBase)',
    '  public',
    '    constructor Create(A: Integer; B: Integer);',
    '    procedure Paint; override;',
    '  end;',
    '  TMainForm = class(TForm)',
    '  public',
    '    procedure Quit;',
    '  end;',
    '  TWorker = class(TObject)',
    '  public',
    '    procedure Quit;',
    '  end;',
    '',
    'function IsCount: Integer;             // IP1',
    'function HasGate: TGateFn;             // IP2',
    'procedure Misc(A: Boolean; N: Integer; Ev: TEvent; Stop: Boolean);',
    '',
    'implementation',
    '',
    'var',
    '  GCount: Integer;',
    '',
    'constructor TBase.Create(A: Integer);',
    'begin',
    '  inherited;',
    'end;',
    '',
    'procedure TBase.Paint;',
    'begin',
    'end;',
    '',
    'constructor TKid.Create(A: Integer; B: Integer);',
    'begin',
    '  inherited;                       // IB2',
    'end;',
    '',
    'procedure TKid.Paint;',
    'begin',
    '  inherited;                       // IB1',
    'end;',
    '',
    'procedure TMainForm.Quit;',
    'begin',
    '  Application.Terminate;           // AT1',
    '  Halt;                            // HL1',
    'end;',
    '',
    'procedure TWorker.Quit;',
    'begin',
    '  Application.Terminate;           // AT2',
    '  Halt;                            // HL2',
    'end;',
    '',
    'procedure TBox.Run;',
    'begin',
    '  WriteLn(''x'');                    // WL2',
    'end;',
    '',
    'function IsCount: Integer;',
    'begin',
    '  Result := 0;',
    'end;',
    '',
    'function HasGate: TGateFn;',
    'begin',
    '  Result := nil;',
    'end;',
    '',
    'procedure TraceMsg(const M: string);',
    'begin',
    '  OutputDebugString(PChar(M));     // OD1',
    'end;',
    '',
    'procedure Work;',
    'begin',
    '  OutputDebugString(''x'');          // OD2',
    'end;',
    '',
    'function MakeFn: TGateFn;',
    'begin',
    '  Result := nil;',
    'end;',
    '',
    'function Plain: Integer;',
    'begin',
    '  Result := 1;',
    'end;',
    '',
    'procedure Verb3(const Cmd: string);',
    'begin',
    '  if Cmd = ''new'' then   // SC1',
    '    Work',
    '  else if Cmd = ''open'' then',
    '    Work',
    '  else if Cmd = ''save'' then',
    '    Work;',
    'end;', '',
    'procedure Verb4(const Cmd: string);',
    'begin',
    '  if Cmd = ''new'' then   // SC2',
    '    Work',
    '  else if Cmd = ''open'' then',
    '    Work',
    '  else if Cmd = ''save'' then',
    '    Work',
    '  else if Cmd = ''close'' then',
    '    Work;',
    'end;', '',
    'procedure Misc(A: Boolean; N: Integer; Ev: TEvent; Stop: Boolean);',
    'const',
    '  MyPi = 3.14159265358979;         // AC1',
    '  Seed = 20261010;                 // UL4',
    '  CapMs = 5000000;                 // UL5',
    'var',
    '  S, Sx, Sy: string;',
    '  I, TimeLim: Integer;',
    '  Btn: TBox;',
    '  ZColor: array[0..3] of Integer;',
    '  Coll: TCollection;',
    '  Lb: TListBox;',
    '  Ok: Boolean;',
    'begin',
    '  if A then begin end else N := 1;               // EC1',
    '  if A then;                                     // EC2',
    '  if A then begin end;                           // EC3',
    '  if False then N := 1;                          // CC1',
    '  if True then N := 2 else N := 3;               // CC2',
    '  while False do N := 4;                         // CC3',
    '  S := IfThen(A, clGreen, clYellow);            // IT1',
    '  S := IfThen(Length(Sx) > 0, Sx[1], '''');        // IT2',
    '  S := IfThen(A, ReadPlain(1), Sy);                 // IT3',
    '  while not Stop do',
    '  begin',
    '    Ev.WaitFor(500);                             // WF1',
    '  end;',
    '  Ev.WaitFor(5000);                              // WF2',
    '  case N of',
    '    0: S := ''a'';                                 // CMN1',
    '    1: S := ''b'';',
    '    2: S := ''c'';',
    '  end;',
    '  case N of',
    '    37211: S := ''x'';                             // CMN2',
    '  end;',
    '  // CMC1 legacy ''TODO: describe.'' sentinel',
    '  // CMC2 TODO: real work',
    '  Btn.Category := 8323156;                       // UL1',
    '  ZColor[1] := 35660031;                         // UL2',
    '  TimeLim := 34560000;                           // UL3',
    '  Ok := Pi > 3.14159265;                         // AC2',
    '  for I := 1 to N do',
    '  begin',
    '    Coll.Items.Add(nil);                         // MB1',
    '    Lb.Items.Add(''x'');                           // MB2',
    '  end;',
    '  Ok := Ev.GetFn()(N);                         // EA1',
    '  Ev.ResetEvent();                             // EA2',
    'end;',
    '',
    'end.']);
end;

function ProgSrc: string;
begin
  Result:= Join([
    'program Fp9Prog;',
    '',
    '{$APPTYPE CONSOLE}',
    '',
    'begin',
    '  WriteLn(''x'');                    // WL1',
    'end.']);
end;

function PkgSrc: string;
begin
  Result:= Join([
    'package Fp9Pkg;', '', '{$R *.res}', '{$ALIGN 8}', '{$RANGECHECKS OFF}', '{$OVERFLOWCHECKS OFF}',
    '{$IMPLICITBUILD ON}', '', 'requires', '  rtl;', '', 'end.']);
end;

function CheckSrc: string;
begin
  Result:= Join([
    'unit Fp9U;', 'interface', 'implementation', 'procedure P;', 'begin', '  {$R-}', '  X := 1;', 'end;', 'end.']);
end;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

{ --json: 2.11 prints equal findings of a file in one line of the text }
function Fires(const pOut, pFile, pRule: string; pLine: Integer): Boolean;
begin
  Result:= False;
  var From: Integer:= pOut.IndexOf('[');
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(From, pOut.LastIndexOf(']') - From + 1));
  try
    if Json is TJSONArray then
      for var E: TJSONValue in TJSONArray(Json) do
        if (E.GetValue<string>('rule', '') = pRule) and (E.GetValue<Integer>('start_line', 0) = pLine)
          and E.GetValue<string>('file_path', '').EndsWith(pFile, True) then Exit(True);
  finally
    Json.Free;
  end;
end;

procedure TDLTV250fpfix259CheckerFpTest.SetupFixture;
const
  CRules = 'string-if-chain,inherited-bare,application-terminate-in-library,halt-in-library,writeln-in-source,outputdebugstring,' +
    'approx-constant,unreadable-literal,empty-conditional,constant-condition,ifthen-both-branches,' +
    'waitfor-result-ignored,case-magic-numbers,compiler-magic-comments,missing-begin-update,empty-argument-list,' +
    'interface-without-guid,public-field,is-prefix-not-boolean';
  COutHead = 700; { characters of the lint output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250fpfix259');
  try
    Fx.Put('src\Fp9.pas', UnitSrc);
    Fx.Put('src\Fp9Prog.dpr', ProgSrc);
    Fx.Put('chk\Fp9U.pas', CheckSrc);
    Fx.Put('pkg\Fp9Pkg.dpk', PkgSrc);
    var Db: string:= Fx.P('checker.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    Fx.OutOnly:= True;
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--json', '--rule', CRules]);
    var Units: TArray<string>:= Fx.Text('src\Fp9.pas').Replace(#13, '').Split([#10]);
    var Progs: TArray<string>:= Fx.Text('src\Fp9Prog.dpr').Replace(#13, '').Split([#10]);
    { id, rule, file (U unit / P program), marker, fires (1) or silent (0), what }
    var Cases: TArray<TArray<string>>:= [
      ['ib1', 'inherited-bare', 'U', 'IB1', '0', 'bare inherited in an override'],
      ['ib2', 'inherited-bare', 'U', 'IB2', '1', 'bare inherited in a hiding constructor (control)'],
      ['at1', 'application-terminate-in-library', 'U', 'AT1', '0', 'Terminate in a TForm descendant'],
      ['at2', 'application-terminate-in-library', 'U', 'AT2', '1', 'Terminate in a plain class (control)'],
      ['hl1', 'halt-in-library', 'U', 'HL1', '0', 'Halt in a TForm descendant'],
      ['hl2', 'halt-in-library', 'U', 'HL2', '1', 'Halt in a plain class (control)'],
      ['wl1', 'writeln-in-source', 'P', 'WL1', '0', 'WriteLn in a console program'],
      ['wl2', 'writeln-in-source', 'U', 'WL2', '1', 'WriteLn in a unit (control)'],
      ['od1', 'outputdebugstring', 'U', 'OD1', '0', 'inside a Trace routine'],
      ['od2', 'outputdebugstring', 'U', 'OD2', '1', 'inside an ordinary routine (control)'],
      ['ac1', 'approx-constant', 'U', 'AC1', '0', 'the const that defines Pi'],
      ['ac2', 'approx-constant', 'U', 'AC2', '1', 'a Pi literal in an expression (control)'],
      ['ul1', 'unreadable-literal', 'U', 'UL1', '0', 'Category id'],
      ['ul2', 'unreadable-literal', 'U', 'UL2', '0', 'colour array element'],
      ['ul4', 'unreadable-literal', 'U', 'UL4', '0', 'Seed const'],
      ['ul3', 'unreadable-literal', 'U', 'UL3', '1', 'a time magnitude (control)'],
      ['ul5', 'unreadable-literal', 'U', 'UL5', '1', 'a cap const (control)'],
      ['ec1', 'empty-conditional', 'U', 'EC1', '0', 'empty begin..end then with an else'],
      ['ec2', 'empty-conditional', 'U', 'EC2', '1', 'if A then; (control)'],
      ['ec3', 'empty-conditional', 'U', 'EC3', '1', 'no-else empty begin..end (control)'],
      ['cc1', 'constant-condition', 'U', 'CC1', '0', 'bare if False then toggle'],
      ['cc2', 'constant-condition', 'U', 'CC2', '1', 'if True then .. else (control)'],
      ['cc3', 'constant-condition', 'U', 'CC3', '1', 'while False (control)'],
      ['it1', 'ifthen-both-branches', 'U', 'IT1', '0', 'IfThen over two plain identifiers'],
      ['it2', 'ifthen-both-branches', 'U', 'IT2', '1', 'IfThen with an indexed branch (control)'],
      ['it3', 'ifthen-both-branches', 'U', 'IT3', '1', 'IfThen with a branch that calls Read.. (control)'],
      ['wf1', 'waitfor-result-ignored', 'U', 'WF1', '0', 'WaitFor pacing a while loop'],
      ['wf2', 'waitfor-result-ignored', 'U', 'WF2', '1', 'one-shot WaitFor (control)'],
      ['cmn1', 'case-magic-numbers', 'U', 'CMN1', '0', 'case labels 0 / 1 / 2'],
      ['cmn2', 'case-magic-numbers', 'U', 'CMN2', '1', 'case label 37211 (control)'],
      ['cmc1', 'compiler-magic-comments', 'U', 'CMC1', '0', 'quoted TODO in prose'],
      ['cmc2', 'compiler-magic-comments', 'U', 'CMC2', '1', 'real TODO (control)'],
      ['mb1', 'missing-begin-update', 'U', 'MB1', '0', 'non-visual TCollection items'],
      ['mb2', 'missing-begin-update', 'U', 'MB2', '1', 'visual list (control)'],
      ['ea1', 'empty-argument-list', 'U', 'EA1', '0', 'F()(ctx) result invoked'],
      ['ea2', 'empty-argument-list', 'U', 'EA2', '1', 'plain F() (control)'],
      ['ig1', 'interface-without-guid', 'U', 'IG1', '0', 'forward interface declaration'],
      ['ig2', 'interface-without-guid', 'U', 'IG2', '1', 'full interface without GUID (control)'],
      ['pf1', 'public-field', 'U', 'PF1', '0', 'data-only class'],
      ['pf2', 'public-field', 'U', 'PF2', '1', 'class with a method (control)'],
      ['ip1', 'is-prefix-not-boolean', 'U', 'IP1', '1', 'IsCount: Integer (control)'],
      ['ip2', 'is-prefix-not-boolean', 'U', 'IP2', '0', 'HasGate returns a procedural type'],
      ['sc1', 'string-if-chain', 'U', 'SC1', '0', '3-way string selector'],
      ['sc2', 'string-if-chain', 'U', 'SC2', '1', '4-link string chain (control)']];
    for var C: TArray<string> in Cases do
    begin
      var IsProg: Boolean:= SameText(C[2], 'P');
      var Wanted: Boolean:= SameText(C[4], '1');
      var Ln: Integer:= LineOf(if IsProg then Progs else Units, '// ' + C[3]);
      var Hit: Boolean:= Fires(Lint.Out, if IsProg then 'Fp9Prog.dpr' else 'Fp9.pas', C[1], Ln);
      FRec.Add(C[0], (Ln > 0) and not (Hit xor Wanted), C[5] + ': ' + C[1] + ' fired=' + BoolToStr(Hit, True) + ' (line ' +
        IntToStr(Ln) + ', wanted ' + C[4] + ') out ' + Copy(Lint.Out, 1, COutHead));
    end;
    var Pkg: TC4Res:= Fx.Run(['lint', Fx.P('pkg\Fp9Pkg.dpk'), '--rule', 'checks-disabled-directive,undocumented-check-suppression']);
    FRec.Add('ck_dpk_silent', not Pkg.Out.Contains('Fp9Pkg.dpk:'), 'the IDE .dpk header block must stay silent: ' + Copy(Pkg.Out, 1, COutHead));
    var Chk: TC4Res:= Fx.Run(['lint', Fx.P('chk\Fp9U.pas'), '--rule', 'checks-disabled-directive']);
    FRec.Add('ck_pas_fires', Chk.Out.Contains('Fp9U.pas:6:'), 'a {$R-} in a unit that nothing restores keeps firing (control): ' + Copy(Chk.Out, 1, COutHead));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250fpfix259CheckerFpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250fpfix259CheckerFpTest.V250fpfix259Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250fpfix259Check', ['index', 'ib1', 'ib2', 'at1', 'at2', 'hl1', 'hl2', 'wl1', 'wl2', 'od1', 'od2', 'ac1', 'ac2', 'ul1', 'ul2', 'ul4', 'ul3', 'ul5', 'ec1', 'ec2', 'ec3', 'cc1', 'cc2', 'cc3', 'it1', 'it2', 'it3', 'wf1', 'wf2', 'cmn1', 'cmn2', 'cmc1', 'cmc2', 'mb1', 'mb2', 'ea1', 'ea2', 'ig1', 'ig2', 'pf1', 'pf2', 'ip1', 'ip2', 'sc1', 'sc2', 'ck_dpk_silent', 'ck_pas_fires']);
  TDUnitX.RegisterTestFixture(TDLTV250fpfix259CheckerFpTest);

end.
