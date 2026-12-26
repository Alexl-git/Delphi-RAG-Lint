unit DLT.T4fs14.FlowOutArgRules;

/// <summary>Twin of run_flow_out_arg_rules.ps1: local-only-out-arg, dead-store-before-out-arg and (by-value arm folded into) used-before-assignment. Liveness counted every call argument as a use, so G.GetOut(X) hid a write-only local and a dead store, and G.Take(X) hid a read of an unassigned local. Names are the case labels: t* must be reported by the rule the name starts with, c* never. Also: OFF means off, the by-value arm is ON by default, a missing ref_types table or a missing index degrades the method-mode cases to silence, lint-all and --rule reach the ids.</summary>
/// <remarks>Twin of run_flow_out_arg_rules.ps1. 49 checks as the runner, same order, arms and loop multiplicities (every loop expanded). The runner's DlSqlite DROP TABLE is replaced by TT4fSqlite on a scratch copy of the scratch index. Every engine call is spawned from the private engine with --rules-dir of the worktree rules. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flow_out_arg_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14FlowOutArgRulesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FlowOutArgCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite;

type
  TFin = record
    Rule: string;
    Name: string;
    Line: Integer;
    Sev: string;
  end;
  TFins = TArray<TFin>;

const
  LO = 'local-only-out-arg';
  DS = 'dead-store-before-out-arg';
  BV = 'used-before-assignment';
  NewRules = LO + ',' + DS;
  TypesSrc = '''
unit uFaTypes;
interface
type
  TBuf = array[0..7] of Byte;
  PInt = ^Integer;
  TPair = record
    A: Integer;
    B: Integer;
  end;
  IThing = interface
    procedure Hit;
  end;
  TGetter = class
  public
    procedure GetOut(out V: Integer);
    procedure GetVar(var V: Integer);
    function TryOut(out V: Integer): Boolean;
    procedure GetIntf(out V: IThing);
    procedure GetObj(out V: TObject);
    procedure Take(V: Integer);
    procedure TakeC(const V: Integer);
    procedure TakeStr(const V: string);
    procedure TakeP(P: PInt);
    procedure TakePtr(P: Pointer);
    procedure TakeBuf(const A: TBuf);
    procedure TakeUntyped(const B);
    procedure Two(out A: Integer; const B: Integer);
    procedure Differ(out A: Integer); overload;
    procedure Differ(const A: Word); overload;
  end;
  TKid = class(TGetter)
  end;
implementation
procedure TGetter.GetOut(out V: Integer); begin V := 1; end;
procedure TGetter.GetVar(var V: Integer); begin Inc(V); end;
function TGetter.TryOut(out V: Integer): Boolean; begin V := 1; Result := True; end;
procedure TGetter.GetIntf(out V: IThing); begin V := nil; end;
procedure TGetter.GetObj(out V: TObject); begin V := nil; end;
procedure TGetter.Take(V: Integer); begin end;
procedure TGetter.TakeC(const V: Integer); begin end;
procedure TGetter.TakeStr(const V: string); begin end;
procedure TGetter.TakeP(P: PInt); begin end;
procedure TGetter.TakePtr(P: Pointer); begin end;
procedure TGetter.TakeBuf(const A: TBuf); begin end;
procedure TGetter.TakeUntyped(const B); begin end;
procedure TGetter.Two(out A: Integer; const B: Integer); begin A := B; end;
procedure TGetter.Differ(out A: Integer); begin A := 1; end;
procedure TGetter.Differ(const A: Word); begin end;
end.
''';
  UseSrc = '''
unit uFaUse;
interface
uses uFaTypes;
procedure Use(const V: Integer);
procedure BareOut(out V: Integer);
procedure LoCases(G: TGetter; K: TKid; U: TNotIndexed; B: Boolean);
procedure DsCases(G: TGetter; U: TNotIndexed; B: Boolean);
procedure BvCases(G: TGetter; K: TKid; U: TNotIndexed; B: Boolean);
implementation
procedure Use(const V: Integer); begin end;
procedure BareOut(out V: Integer); begin V := 1; end;

procedure LoCases(G: TGetter; K: TKid; U: TNotIndexed; B: Boolean);
var
  tloMethod, tloKid, tloAgain, tloBare: Integer;
  cloVar, cloRead, cloUnknown, cloCond, cloCondIf, cloDiffer, cloBoth, cloCaptured: Integer;
  cloPair: TPair;
  cloWriteOnly: Integer;
  P: TProc;
begin
  G.GetOut(tloMethod);
  K.GetOut(tloKid);
  G.GetOut(tloAgain);
  G.GetOut(tloAgain);
  BareOut(tloBare);
  G.GetVar(cloVar);
  G.GetOut(cloRead);
  Use(cloRead);
  U.GetOut(cloUnknown);
  if B and G.TryOut(cloCond) then Use(1);
  Use(if B then G.TryOut(cloCondIf) else 0);
  G.Differ(cloDiffer);
  G.Two(cloBoth, cloBoth);
  G.GetOut(cloPair.A);
  G.GetOut(cloCaptured);
  P := procedure begin Use(cloCaptured); end;
  cloWriteOnly := 1;
end;

procedure DsCases(G: TGetter; U: TNotIndexed; B: Boolean);
var
  tdsMethod, tdsBare, tdsInline: Integer;
  cdsVar, cdsReadFirst, cdsCond, cdsBranch, cdsTry, cdsUnknown, tloNever, cdsOverwrite: Integer;
  cdsIntf: IThing;
  cdsObj: TObject;
begin
  tdsMethod := 1;
  G.GetOut(tdsMethod);
  Use(tdsMethod);
  tdsBare := 1;
  BareOut(tdsBare);
  Use(tdsBare);
  tdsInline := 1;
  if B then Use(2);
  G.GetOut(tdsInline);
  Use(tdsInline);

  cdsVar := 1;
  G.GetVar(cdsVar);
  Use(cdsVar);
  cdsReadFirst := 1;
  Use(cdsReadFirst);
  G.GetOut(cdsReadFirst);
  Use(cdsReadFirst);
  cdsCond := 1;
  if B and G.TryOut(cdsCond) then Use(3);
  Use(cdsCond);
  cdsBranch := 1;
  if B then G.GetOut(cdsBranch);
  Use(cdsBranch);
  cdsTry := 1;
  try
    G.GetOut(cdsTry);
  except
    Use(cdsTry);
  end;
  Use(cdsTry);
  cdsUnknown := 1;
  U.GetOut(cdsUnknown);
  Use(cdsUnknown);
  tloNever := 1;
  G.GetOut(tloNever);
  cdsIntf := nil;
  G.GetIntf(cdsIntf);
  cdsIntf.Hit;
  cdsObj := nil;
  try
    G.GetObj(cdsObj);
  finally
    cdsObj.Free;
  end;
  cdsOverwrite := 1;
  cdsOverwrite := 2;
  Use(cdsOverwrite);
end;

procedure BvCases(G: TGetter; K: TKid; U: TNotIndexed; B: Boolean);
var
  tbvDefinite, tbvConst, tbvKid, tbvMay, tbvOuter, tbvUntyped: Integer;
  cbvAssigned, cbvVar, cbvOut, cbvUnknown, cbvGuard, cbvP, cbvNp, cbvDiffer, cbvBoth: Integer;
  cbvStr: string;
  cbvBuf: TBuf;
  cbvPtr: PInt;
  cbvBare: Integer;
begin
  G.Take(tbvDefinite);
  G.TakeC(tbvConst);
  K.Take(tbvKid);
  if B then tbvMay := 1;
  G.Take(tbvMay);
  G.Take(tbvOuter);
  tbvOuter := 2;
  Use(tbvOuter);

  cbvAssigned := 1;
  G.Take(cbvAssigned);
  G.GetVar(cbvVar);
  G.GetOut(cbvOut);
  G.Take(cbvOut);
  U.Take(cbvUnknown);
  if B then cbvGuard := 1;
  if B then G.Take(cbvGuard);
  G.TakeStr(cbvStr);
  G.TakeBuf(cbvBuf);
  G.TakeP(cbvP);
  G.TakePtr(cbvPtr);
  G.TakeUntyped(tbvUntyped);
  G.Differ(cbvDiffer);
  G.Two(cbvBoth, cbvBoth);
  Use(cbvBare);
  with G do Take(cbvNp);
end;
end.
''';

function Findings(const pJson: string): TFins;
begin
  Result:= nil;
  var B: Integer:= pJson.IndexOf('[');
  if B < 0 then Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
      begin
        var F: TFin;
        F.Rule:= C4Str(V, 'rule');
        var M: TMatch:= TRegEx.Match(C4Str(V, 'message'), '"([^"]+)"');
        F.Name:= if M.Success then M.Groups[1].Value else '';
        F.Line:= C4Int(V, 'start_line');
        F.Sev:= C4Str(V, 'severity');
        Result:= Result + [F];
      end;
  finally
    J.Free;
  end;
end;

function Has(const pF: TFins; const pRule, pName: string): Boolean;
begin
  Result:= False;
  for var F: TFin in pF do
    if SameText(F.Rule, pRule) and SameText(F.Name, pName) then Exit(True);
end;

function CountOf(const pF: TFins; const pRule, pName: string; const pSev: string = ''): Integer;
begin
  Result:= 0;
  for var F: TFin in pF do
    if (F.Rule = pRule) and SameText(F.Name, pName) and ((pSev = '') or (F.Sev = pSev)) then Inc(Result);
end;

function RuleCount(const pF: TFins; const pRule: string): Integer;
begin
  Result:= 0;
  for var F: TFin in pF do
    if F.Rule = pRule then Inc(Result);
end;

function FindOne(const pF: TFins; const pRule, pName: string; out pLine: Integer): Integer;
begin
  Result:= 0;
  pLine:= 0;
  for var F: TFin in pF do
    if (F.Rule = pRule) and SameText(F.Name, pName) then
    begin
      Inc(Result);
      if Result = 1 then pLine:= F.Line;
    end;
end;

function ControlHits(const pF: TFins; const pRule: string): string;
begin
  Result:= '';
  for var F: TFin in pF do
    if (F.Rule = pRule) and F.Name.StartsWith('c', True) and (not SameText(F.Name, 'cbvBare')) then Result:= Result + F.Name + ',';
end;

function Signature(const pF: TFins; const pSkipA, pSkipB: string): string;
begin
  Result:= '';
  for var F: TFin in pF do
    if (F.Rule <> pSkipA) and (F.Rule <> pSkipB) then
      Result:= Result + F.Rule + ':' + IntToStr(F.Line) + ':' + F.Name + '|';
end;

procedure TDLT4fs14FlowOutArgRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-flowout');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    Fx.Put('src\uFaTypes.pas', TypesSrc);
    Fx.Put('src\uFaUse.pas', UseSrc);
    var Src: string:= Fx.P('src');
    var Db: string:= TT4fDb.Guard(Fx.P('fa.sqlite'));
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    var Old: string:= TT4fDb.Guard(Fx.P('fa-notable.sqlite'));
    TFile.Copy(Db, Old);
    TT4fSqlite.Exec(Old, 'DROP TABLE ref_types');
    var Use: string:= Fx.P('src\uFaUse.pas');
    var Lint: TFunc<TArray<string>, TFins>:= function(pArgs: TArray<string>): TFins
      begin
        var A: TArray<string>:= ['lint', Use];
        A:= A + pArgs + ['--json'];
        Result:= Findings(TT3.Go(Fx, A).StdOut);
      end;
    var On: TFins:= Lint(['--db', Db, '--rules-dir', Rules, '--enable', NewRules]);
    var Off: TFins:= Lint(['--db', Old, '--rules-dir', Rules, '--enable', NewRules]);
    var Dflt: TFins:= Lint(['--db', Db, '--rules-dir', Rules]);
    var Bare: TFins:= Lint(['--rules-dir', Rules, '--enable', NewRules]);
    var AllT: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--rules-dir', Rules, '--enable', NewRules, '--quiet']).Both;

    // Triggers.
    for var N: string in ['tloMethod', 'tloKid', 'tloAgain', 'tloBare', 'tloNever'] do
      FRec.Add('T ' + LO + ' ' + N, Has(On, LO, N));
    for var N: string in ['tdsMethod', 'tdsBare', 'tdsInline'] do
      FRec.Add('T ' + DS + ' ' + N, Has(On, DS, N));
    for var N: string in ['tbvDefinite', 'tbvConst', 'tbvKid', 'tbvMay', 'tbvOuter'] do
      FRec.Add('T ' + BV + ' ' + N, Has(On, BV, N) and ((N <> 'tbvConst') or Has(On, BV, 'tbvUntyped'))); { 2.9: an untyped const parameter is a read as well }

    // Each trigger once, at the place the rule promises.
    FRec.Add('T tloAgain is one finding, at the declaration', CountOf(On, LO, 'tloAgain') = 1);
    var UseLines: TArray<string>:= TFile.ReadAllLines(Use);
    var Ln: Integer;
    var Cnt: Integer:= FindOne(On, DS, 'tdsMethod', Ln);
    FRec.Add('T ' + DS + ' reports the store''s line', (Cnt = 1) and (Ln >= 1) and (Ln <= Length(UseLines)) and TRegEx.IsMatch(UseLines[Ln - 1], 'tdsMethod := 1'));
    Cnt:= FindOne(On, BV, 'tbvDefinite', Ln);
    FRec.Add('T ' + BV + ' reports the call''s line', (Cnt = 1) and (Ln >= 1) and (Ln <= Length(UseLines)) and TRegEx.IsMatch(UseLines[Ln - 1], 'G\.Take\(tbvDefinite\)'));

    // Severity follows what the lattice knows.
    FRec.Add('T ' + BV + ' definite is error', CountOf(On, BV, 'tbvDefinite', 'error') = 1);
    FRec.Add('T ' + BV + ' possible is warning', CountOf(On, BV, 'tbvMay', 'warning') = 1);

    // Controls: no c* anywhere under a new rule.
    for var R: string in [LO, DS, BV] do
      FRec.Add('C ' + R + ' reports no control', ControlHits(On, R) = '', ControlHits(On, R));
    FRec.Add('C the parent write-only-local still fires', Has(On, 'write-only-local', 'cloWriteOnly'));
    FRec.Add('C the parent overwrite-before-read still fires', Has(On, 'overwrite-before-read', 'cdsOverwrite'));
    FRec.Add('C the parent used-before-assignment still fires', Has(On, 'used-before-assignment', 'cbvBare'));
    FRec.Add('C no line carries both overwrite-before-read and ' + DS, not Has(On, DS, 'cdsOverwrite'));
    FRec.Add('C ' + DS + ' leaves a never-read local to ' + LO, (not Has(On, DS, 'tloNever')) and Has(On, LO, 'tloNever'));

    // OFF means off, and the default run is what it was.
    for var R: string in [LO, DS] do
      FRec.Add('OFF ' + R + ' silent without --enable', RuleCount(Dflt, R) = 0);
    for var N: string in ['tbvDefinite', 'tbvConst', 'tbvKid', 'tbvMay', 'tbvOuter'] do
      FRec.Add('ON ' + BV + ' ' + N + ' in a default run', Has(Dflt, BV, N));
    FRec.Add('OFF every other rule answers the same with the new ones enabled', Signature(On, LO, DS) = Signature(Dflt, '', ''));

    // Degradation: a method's mode is F1; a bare same-unit signature is not.
    for var N: string in ['tloMethod', 'tloKid'] do
    begin
      FRec.Add('NOTABLE ' + N + ' silent', not Has(Off, LO, N));
      FRec.Add('NOINDEX ' + N + ' silent', not Has(Bare, LO, N));
    end;
    FRec.Add('NOTABLE tdsMethod silent', not Has(Off, DS, 'tdsMethod'));
    FRec.Add('NOTABLE tbvDefinite silent', not Has(Off, BV, 'tbvDefinite'));
    FRec.Add('NOINDEX tbvDefinite silent', not Has(Bare, BV, 'tbvDefinite'));
    FRec.Add('NOTABLE the bare out still reports', Has(Off, LO, 'tloBare'));
    FRec.Add('NOINDEX the bare out still reports', Has(Bare, LO, 'tloBare'));
    FRec.Add('NOINDEX the bare dead store still reports', Has(Bare, DS, 'tdsBare'));

    // lint-all reaches the rules too.
    FRec.Add('LINT-ALL reports all three', ContainsText(AllT, LO) and ContainsText(AllT, DS) and ContainsText(AllT, 'used-before-assignment: Local "tbvDefinite"'));
    // --rule narrows to the flow checker.
    for var R: string in [LO, DS, BV] do
    begin
      var Nr: TFins:= Lint(['--db', Db, '--rules-dir', Rules, '--rule', R]);
      FRec.Add('RULE --rule ' + R + ' answers', RuleCount(Nr, R) > 0);
      if R = BV then FRec.Add('RULE --rule ' + R + ' runs the by-value arm', Has(Nr, BV, 'tbvDefinite'));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14FlowOutArgRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14FlowOutArgRulesTest.T1FlowOutArgCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= nil;
  for var N: string in ['tloMethod', 'tloKid', 'tloAgain', 'tloBare', 'tloNever'] do
    Result:= Result + ['T ' + LO + ' ' + N];
  for var N: string in ['tdsMethod', 'tdsBare', 'tdsInline'] do
    Result:= Result + ['T ' + DS + ' ' + N];
  for var N: string in ['tbvDefinite', 'tbvConst', 'tbvKid', 'tbvMay', 'tbvOuter'] do
    Result:= Result + ['T ' + BV + ' ' + N];
  Result:= Result + ['T tloAgain is one finding, at the declaration', 'T ' + DS + ' reports the store''s line', 'T ' + BV + ' reports the call''s line',
    'T ' + BV + ' definite is error', 'T ' + BV + ' possible is warning'];
  for var R: string in [LO, DS, BV] do
    Result:= Result + ['C ' + R + ' reports no control'];
  Result:= Result + ['C the parent write-only-local still fires', 'C the parent overwrite-before-read still fires', 'C the parent used-before-assignment still fires',
    'C no line carries both overwrite-before-read and ' + DS, 'C ' + DS + ' leaves a never-read local to ' + LO];
  for var R: string in [LO, DS] do
    Result:= Result + ['OFF ' + R + ' silent without --enable'];
  for var N: string in ['tbvDefinite', 'tbvConst', 'tbvKid', 'tbvMay', 'tbvOuter'] do
    Result:= Result + ['ON ' + BV + ' ' + N + ' in a default run'];
  Result:= Result + ['OFF every other rule answers the same with the new ones enabled'];
  for var N: string in ['tloMethod', 'tloKid'] do
    Result:= Result + ['NOTABLE ' + N + ' silent', 'NOINDEX ' + N + ' silent'];
  Result:= Result + ['NOTABLE tdsMethod silent', 'NOTABLE tbvDefinite silent', 'NOINDEX tbvDefinite silent', 'NOTABLE the bare out still reports',
    'NOINDEX the bare out still reports', 'NOINDEX the bare dead store still reports', 'LINT-ALL reports all three'];
  for var R: string in [LO, DS, BV] do
  begin
    Result:= Result + ['RULE --rule ' + R + ' answers'];
    if R = BV then Result:= Result + ['RULE --rule ' + R + ' runs the by-value arm'];
  end;
end;

initialization
  TC4Registry.Add('T1FlowOutArgCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs14FlowOutArgRulesTest);

end.
