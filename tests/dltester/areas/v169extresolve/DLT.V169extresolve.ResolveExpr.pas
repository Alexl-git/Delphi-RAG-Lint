unit DLT.V169extresolve.ResolveExpr;

/// <summary>Lane EXT-RESOLVE-EXPR (1.69, extraction): the extractor records a container Resolve&lt;I&gt; /
/// TryResolve&lt;I&gt; in ANY expression position -- an if / while condition, an argument, the receiver of a member
/// access, an assignment target -- as the same di-resolve ref (name_text = I, enclosing routine) it already wrote for
/// an assigned or statement-position Resolve. Before 1.69 only those two forms were recorded, so every DI consumer
/// (di-* rules, container-map, thread-map, wiring) missed the rest.</summary>
/// <remarks>Fixture tests\dltester\areas\v169extresolve\fixtures\resolve is copied to a scratch folder and indexed
/// into a scratch DB. Each fixture line tagged `RES:I` must hold exactly one di-resolve ref named I; no untagged line
/// may hold one (one row per site: the statement / assignment forms are not counted twice). Positive controls: the
/// assigned and the statement-chain forms (recorded before 1.69). Consumer check: di-resolve-unregistered fires on
/// exactly the FIRE lines (the two IErB Resolve sites; never the TryResolve). Category v169extresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Every container Resolve site is a di-resolve ref, whatever expression holds it.</summary>
  [TestFixture]
  [Category('v169extresolve')]
  TDLTV169ExtresolveResolveExprTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V169ExtresolveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T3s3.Common,
  DLT.TwinKit;

const
  CUseUnit = 'ERUse.pas';
  CRuleRes = 'di-resolve-unregistered';
  CRoutine = 'UseAll';
  CFireResolves = 2; { FIRE lines of the fixture }
  CSql = 'SELECT r.start_line, r.name_text, COALESCE(s.name, '''') AS encl FROM refs r ' +
    'LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE r.kind = ''di-resolve'' ORDER BY r.start_line';

{ "line:I" for every di-resolve row, in line order. }
function RowKeys(const pRows: TTwinRows; out pEnclOk: Boolean): TArray<string>;
begin
  Result:= nil;
  pEnclOk:= Length(pRows.Rows) > 0;
  for var Row in pRows.Rows do
  begin
    Result:= Result + [Row[0] + ':' + Row[1]];
    if not SameText(Row[2], CRoutine) then pEnclOk:= False;
  end;
end;

{ "line:I" for every fixture line tagged RES:I. }
function TaggedKeys(const pText: string): TArray<string>;
begin
  Result:= nil;
  var Lines: TArray<string>:= pText.Split([sLineBreak]);
  for var i:= 0 to High(Lines) do
  begin
    var M: TMatch:= TRegEx.Match(Lines[i], '// .*RES:(\w+)');
    if M.Success then Result:= Result + [IntToStr(i + 1) + ':' + M.Groups[1].Value];
  end;
end;

procedure TDLTV169ExtresolveResolveExprTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169extresolve');
  try
    var Src: string:= Fx.P('resolve');
    Fx.CopyFixture('tests\dltester\areas\v169extresolve\fixtures\resolve', 'resolve');
    Fx.Put('cfg.json', '{}');
    var Db: string:= Fx.P('resolve.sqlite');
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('x0 fixture indexed', TFile.Exists(Db), '');
    var Use: string:= TFile.ReadAllText(TPath.Combine(Src, CUseUnit));
    var EnclOk: Boolean;
    var Got: TArray<string>:= RowKeys(TT3.Sql(Fx, Db, CSql), EnclOk);
    var Want: TArray<string>:= TaggedKeys(Use);
    var Detail: string:= '(got: ' + TTwinKit.Join(Got) + '; want: ' + TTwinKit.Join(Want) + ')';
    var KeyOf: TFunc<string, string, string>:=
      function(pTag, pIntf: string): string
      begin
        Result:= IntToStr(TT3.LineOfText(Use, pTag)) + ':' + pIntf;
      end;
    FRec.Add('x1 positive control: an assigned Resolve is recorded', TTwinKit.Has(Got, KeyOf('RES:IErA assigned', 'IErA')), Detail);
    FRec.Add('x2 positive control: a statement chain Resolve<I>.Run is recorded', TTwinKit.Has(Got, KeyOf('RES:IErA statement chain', 'IErA')), Detail);
    FRec.Add('x3 a Resolve in an if-condition is recorded', TTwinKit.Has(Got, KeyOf('RES:IErA if-condition', 'IErA')), Detail);
    FRec.Add('x4 a Resolve passed as an argument is recorded', TTwinKit.Has(Got, KeyOf('RES:IErA argument', 'IErA')), Detail);
    FRec.Add('x5 a Resolve<I>.Member in a condition is recorded', TTwinKit.Has(Got, KeyOf('RES:IErA member access in a condition', 'IErA')), Detail);
    FRec.Add('x6 a TryResolve in a condition is recorded', TTwinKit.Has(Got, KeyOf('RES:IErB TryResolve in a condition', 'IErB')), Detail);
    FRec.Add('x7 an inline var initialised by a Resolve is recorded', TTwinKit.Has(Got, KeyOf('RES:IErA inline var', 'IErA')), Detail);
    FRec.Add('x8 a Resolve<I>.Prop assignment target is recorded', TTwinKit.Has(Got, KeyOf('RES:IErB assignment target', 'IErB')), Detail);
    FRec.Add('x9 a Resolve in an argument of an assignment rhs is recorded', TTwinKit.Has(Got, KeyOf('RES:IErB argument inside an assignment', 'IErB')), Detail);
    FRec.Add('x10 a Resolve in a while-condition is recorded', TTwinKit.Has(Got, KeyOf('RES:IErA while-condition', 'IErA')), Detail);
    FRec.Add('x11 exactly one row per tagged site, none elsewhere', (Length(Got) = Length(Want)) and
      (Length(TTwinKit.Minus(Got, Want)) = 0) and (Length(TTwinKit.Minus(Want, Got)) = 0), Detail);
    FRec.Add('x12 every row names its enclosing routine', EnclOk, Detail);
    var RGot: TArray<string>:= TT3s3.Found(Fx, ['--db', Db, '--config', Fx.P('cfg.json'), '--rule', CRuleRes]);
    var RWant: TArray<string>:= TT3s3.Wanted(Src, CRuleRes);
    FRec.Add('x13 di-resolve-unregistered fires on exactly the FIRE lines, once each (2)', (Length(RWant) = CFireResolves) and
      (Length(RGot) = CFireResolves) and (Length(TTwinKit.Minus(RGot, RWant)) = 0) and (Length(TTwinKit.Minus(RWant, RGot)) = 0),
      '(got: ' + TTwinKit.Join(RGot) + '; want: ' + TTwinKit.Join(RWant) + ')');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV169ExtresolveResolveExprTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV169ExtresolveResolveExprTest.V169ExtresolveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V169ExtresolveCheck', ['x0 fixture indexed',
    'x1 positive control: an assigned Resolve is recorded',
    'x2 positive control: a statement chain Resolve<I>.Run is recorded',
    'x3 a Resolve in an if-condition is recorded',
    'x4 a Resolve passed as an argument is recorded',
    'x5 a Resolve<I>.Member in a condition is recorded',
    'x6 a TryResolve in a condition is recorded',
    'x7 an inline var initialised by a Resolve is recorded',
    'x8 a Resolve<I>.Prop assignment target is recorded',
    'x9 a Resolve in an argument of an assignment rhs is recorded',
    'x10 a Resolve in a while-condition is recorded',
    'x11 exactly one row per tagged site, none elsewhere',
    'x12 every row names its enclosing routine',
    'x13 di-resolve-unregistered fires on exactly the FIRE lines, once each (2)']);
  TDUnitX.RegisterTestFixture(TDLTV169ExtresolveResolveExprTest);

end.
