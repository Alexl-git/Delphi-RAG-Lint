unit DLT.T4ds4.LintTree;

/// <summary>Twin of run_lint_tree.ps1: lint-tree (stale cross-unit references after an interface edit): lint-all stays silent on the break (premise); a baseline is written without BOM, with both version stamps and index ids; an unchanged or implementation-only buffer reports changed=false, no findings and no closure; removing three interface symbols reports call / member-access / read references, the removed symbols and a one-dependent closure; an ambiguous const name is suppressed AND counted; a foreign-version baseline is refused with exit 0 and no findings; a missing --unit exits 2 on stderr.</summary>
/// <remarks>28 runner checks -> 28 tests, 1:1 (ids = the runner Check names). The fixture units and buffers are written in Delphi; every engine call is a spawned engine (stdout, stderr and exit code apart). Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_tree.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4LintTreeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1TreeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..27] of string = (
    'engine present',
    'fixture indexed',
    'PREMISE: lint-all reports nothing about the broken references',
    'baseline written',
    'baseline has NO UTF-8 BOM',
    'baseline carries both version stamps',
    'baseline symbols carry index ids',
    'NEG unchanged buffer -> changed=false',
    'NEG unchanged buffer -> no findings',
    'NEG unchanged buffer -> closure NOT computed',
    'NEG implementation-only edit -> changed=false',
    'NEG implementation-only edit -> no findings',
    'POS removing interface symbols -> changed=true',
    'POS a call-kind reference is reported',
    'POS a MEMBER-ACCESS reference is reported',
    'POS a read-kind (const) reference is reported',
    'POS three interface symbols are listed as removed',
    'POS the closure names the one dependent',
    'the delta arrays do NOT collide with the changed boolean',
    'GATE an ambiguous name is suppressed',
    'GATE the suppression is COUNTED, not silent',
    'GATE the const finding is gone',
    'GATE routine findings are UNAFFECTED by a name collision',
    'STAMP a foreign baseline is refused',
    'STAMP refusing is exit 0, not an error',
    'STAMP a refused run reports no findings',
    'ARGS a missing --unit exits 2',
    'ARGS the message goes to STDERR');
  UB: array[0..32] of string = (
    'unit uB;', '', 'interface', '', 'const', '  BConst = 42;', '', 'var', '  BVar: Integer;', '', 'type', '  TWidget = class(TObject)', '  public',
    '    procedure DoThing;', '    function Value: Integer;', '  end;', '', 'procedure FreeProc;', '', 'implementation', '',
    'procedure TWidget.DoThing;', 'begin', 'end;', '', 'function TWidget.Value: Integer;', 'begin', '  Result := 0;', 'end;', '',
    'procedure FreeProc;', 'begin', 'end;');
  UA: array[0..27] of string = (
    'unit uA;', '', 'interface', '', 'uses', '  uB;', '', 'procedure UseIt;', '', 'implementation', '', 'procedure UseIt;', 'var', '  W: TWidget;',
    '  I: Integer;', 'begin', '  W := TWidget.Create;', '  try', '    W.DoThing;', '    I := W.Value;', '    I := I + BConst + BVar;', '    Writeln(I);',
    '  finally', '    W.Free;', '  end;', '  FreeProc;', 'end;', '');
  REDUCED = 'unit uB;'#13#10#13#10'interface'#13#10#13#10'var'#13#10'  BVar: Integer;'#13#10#13#10'type'#13#10'  TWidget = class(TObject)'#13#10'  public'#13#10 +
    '    procedure DoThing;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'procedure TWidget.DoThing;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  UC = 'unit uC;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  BConst = 99;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  SYMBOLS_REMOVED = 3;

type
  /// <summary>One lint-tree run: the exit code, stderr text and the parsed JSON (freed by the owner).</summary>
  TTreeRun = record
    Exit: Integer;
    Err: string;
    Raw: string;
    Json: TJSONValue;
  end;

/// <summary>The runner uB.pas text (ASCII, CRLF); pImplOnly changes FreeProc body only.</summary>
function UBText: string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(UB) do
    Result:= Result + UB[I] + #13#10;
  Result:= Result + #13#10'end.'#13#10;
end;

/// <summary>The runner uB.implonly.pas text: the same interface, a different FreeProc body.</summary>
function UBImplOnlyText: string;
begin
  Result:= UBText.Replace('procedure FreeProc;'#13#10'begin'#13#10'end;', 'procedure FreeProc;'#13#10'begin'#13#10'  Writeln(99);'#13#10'end;');
end;

function UAText: string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(UA) do
    Result:= Result + UA[I] + #13#10;
  Result:= Result + 'end.'#13#10;
end;

function RunTree(pFx: TC4Fx; const pArgs: array of string): TTreeRun;
begin
  var A: TArray<string>:= ['lint-tree'];
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--format', 'json'];
  var R: TDLProcResult:= TT3.Go(pFx, A);
  Result.Exit:= R.ExitCode;
  Result.Err:= R.StdErr;
  Result.Raw:= R.StdOut + R.StdErr;
  Result.Json:= TJSONObject.ParseJSONValue(Trim(R.StdOut));
end;

/// <summary>A JSON member by path; nil for a missing or null member.</summary>
function Jv(pJ: TJSONValue; const pPath: string): TJSONValue;
begin
  Result:= (if pJ = nil then nil else pJ.FindValue(pPath));
  if Result is TJSONNull then
    Result:= nil;
end;

/// <summary>The runner's `.Count` of a member: array length, 0 when absent.</summary>
function JCount(pJ: TJSONValue; const pPath: string): Integer;
begin
  var V: TJSONValue:= Jv(pJ, pPath);
  Result:= (if V is TJSONArray then TJSONArray(V).Count else 0);
end;

function JBoolIs(pJ: TJSONValue; const pPath: string; pWant: Boolean): Boolean;
begin
  var V: TJSONValue:= Jv(pJ, pPath);
  Result:= (V is TJSONBool) and (TJSONBool(V).AsBoolean = pWant);
end;

function JInt(pJ: TJSONValue; const pPath: string): Integer;
begin
  var V: TJSONValue:= Jv(pJ, pPath);
  Result:= (if V is TJSONNumber then TJSONNumber(V).AsInt else -1);
end;

/// <summary>The ref_kind of every finding.</summary>
function Kinds(pJ: TJSONValue): string;
begin
  Result:= ',';
  var V: TJSONValue:= Jv(pJ, 'findings');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if E.FindValue('ref_kind') <> nil then
        Result:= Result + E.FindValue('ref_kind').Value + ',';
end;

procedure TDLT4ds4LintTreeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4linttree');
  try
    FRec.Add(IDS[0], TFile.Exists(TT3.Exe), TT3.Exe);
    var Src: string:= Fx.P('src');
    var Buf: string:= Fx.P('buf');
    var Unit_: string:= TPath.Combine(Src, 'uB.pas');
    var Db: string:= Fx.P('fx.sqlite');
    var Base: string:= Fx.P('uB.base.json');
    TT4s4.Put(Unit_, UBText);
    TT4s4.Put(TPath.Combine(Src, 'uA.pas'), UAText);
    TT4s4.Put(TPath.Combine(Buf, 'uB.reduced.pas'), REDUCED);
    TT4s4.Put(TPath.Combine(Buf, 'uB.implonly.pas'), UBImplOnlyText);
    TT3.Go(Fx, ['index', Src, '--db', Db, '--rebuild']);
    FRec.Add(IDS[1], TFile.Exists(Db), Db);
    // case 1: the premise -- lint-all is silent on this break
    var Saved: string:= TFile.ReadAllText(Unit_, TEncoding.ASCII);
    TFile.WriteAllText(Unit_, REDUCED, TEncoding.ASCII);
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    var La: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--quiet']).StdOut;
    FRec.Add(IDS[2], TRegEx.Matches(La, 'stale-interface-reference|no longer declares').Count = 0, 'if this fails, a rule now covers this and the lint-tree justification changed');
    TFile.WriteAllText(Unit_, Saved, TEncoding.ASCII);
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    // baseline
    var R: TTreeRun:= RunTree(Fx, ['--unit', Unit_, '--db', Db, '--write-baseline', Base]);
    R.Json.Free;
    FRec.Add(IDS[3], (R.Exit = 0) and TFile.Exists(Base), R.Raw);
    var Bytes: TBytes:= (if TFile.Exists(Base) then TFile.ReadAllBytes(Base) else nil);
    FRec.Add(IDS[4], (Length(Bytes) > 0) and not TT4s4.HasUtf8Bom(Bytes), '');
    var Bj: TJSONValue:= (if Length(Bytes) > 0 then TJSONObject.ParseJSONValue(TFile.ReadAllText(Base, TEncoding.UTF8)) else nil);
    try
      var Ev: TJSONValue:= Jv(Bj, 'extractor_version');
      FRec.Add(IDS[5], (Ev <> nil) and (Ev.Value <> '') and (JInt(Bj, 'schema_version') > 0), 'without them a baseline diffs against another parse');
      var Syms: TJSONValue:= Jv(Bj, 'symbols');
      var WithId: Integer:= 0;
      var All: Integer:= JCount(Bj, 'symbols');
      if Syms is TJSONArray then
        for var E: TJSONValue in TJSONArray(Syms) do
          if JInt(E, 'id') > 0 then
            Inc(WithId);
      FRec.Add(IDS[6], (All > 0) and (WithId = All), 'ids ' + IntToStr(WithId) + '/' + IntToStr(All));
    finally
      Bj.Free;
    end;
    // case 2: unchanged buffer
    R:= RunTree(Fx, ['--unit', Unit_, '--db', Db, '--baseline', Base]);
    try
      FRec.Add(IDS[7], JBoolIs(R.Json, 'changed', False), R.Raw);
      FRec.Add(IDS[8], JCount(R.Json, 'findings') = 0, '');
      FRec.Add(IDS[9], Jv(R.Json, 'closure') = nil, 'a recursive CTE on every idle keystroke');
    finally
      R.Json.Free;
    end;
    // case 3: implementation-only edit
    R:= RunTree(Fx, ['--unit', Unit_, '--db', Db, '--buffer', TPath.Combine(Buf, 'uB.implonly.pas'), '--baseline', Base]);
    try
      FRec.Add(IDS[10], JBoolIs(R.Json, 'changed', False), R.Raw);
      FRec.Add(IDS[11], JCount(R.Json, 'findings') = 0, '');
    finally
      R.Json.Free;
    end;
    // case 4: the regression fence
    R:= RunTree(Fx, ['--unit', Unit_, '--db', Db, '--buffer', TPath.Combine(Buf, 'uB.reduced.pas'), '--baseline', Base]);
    try
      FRec.Add(IDS[12], JBoolIs(R.Json, 'changed', True), R.Raw);
      var K: string:= Kinds(R.Json);
      FRec.Add(IDS[13], K.Contains(',call,'), 'kinds: ' + K);
      FRec.Add(IDS[14], K.Contains(',member-access,'), 'a kind=call filter drops every PARENLESS function call');
      FRec.Add(IDS[15], K.Contains(',read,'), 'consts carry no symbol_id and come through the gated name join');
      FRec.Add(IDS[16], JCount(R.Json, 'removed_symbols') = SYMBOLS_REMOVED, 'got ' + IntToStr(JCount(R.Json, 'removed_symbols')));
      FRec.Add(IDS[17], (JInt(R.Json, 'closure.total') = 1) and (JInt(R.Json, 'closure.direct') = 1), 'total=' + IntToStr(JInt(R.Json, 'closure.total')) + ' direct=' + IntToStr(JInt(R.Json, 'closure.direct')));
      // case 5: no duplicate key
      FRec.Add(IDS[18], Jv(R.Json, 'changed') is TJSONBool, '');
    finally
      R.Json.Free;
    end;
    // case 6: the ambiguity gate
    TT4s4.Put(TPath.Combine(Src, 'uC.pas'), UC);
    TT3.Go(Fx, ['index', Src, '--db', Db, '--rebuild']);
    var Base2: string:= Fx.P('uB.base2.json');
    RunTree(Fx, ['--unit', Unit_, '--db', Db, '--write-baseline', Base2]).Json.Free;
    var R2: TTreeRun:= RunTree(Fx, ['--unit', Unit_, '--db', Db, '--buffer', TPath.Combine(Buf, 'uB.reduced.pas'), '--baseline', Base2]);
    try
      var K2: string:= Kinds(R2.Json);
      FRec.Add(IDS[19], JInt(R2.Json, 'suppressed_ambiguous') >= 1, 'suppressed=' + IntToStr(JInt(R2.Json, 'suppressed_ambiguous')));
      FRec.Add(IDS[20], Jv(R2.Json, 'suppressed_ambiguous') <> nil, 'an uncounted suppression is the all-clear this verb exists to prevent');
      FRec.Add(IDS[21], not K2.Contains(',read,'), 'kinds: ' + K2);
      FRec.Add(IDS[22], K2.Contains(',call,') and K2.Contains(',member-access,'), 'a resolved symbol_id is unambiguous however many units share the name');
    finally
      R2.Json.Free;
    end;
    // case 7: a baseline from another extraction is refused
    var Stale: string:= Fx.P('uB.stale.json');
    var Sj: TJSONObject:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Base2, TEncoding.UTF8)) as TJSONObject;
    try
      Sj.RemovePair('extractor_version').Free;
      Sj.AddPair('extractor_version', '0.0.0-not-this-one');
      TFile.WriteAllText(Stale, Sj.ToJSON, TEncoding.ASCII);
    finally
      Sj.Free;
    end;
    var R3: TTreeRun:= RunTree(Fx, ['--unit', Unit_, '--db', Db, '--baseline', Stale]);
    try
      var Reason: TJSONValue:= Jv(R3.Json, 'reason');
      FRec.Add(IDS[23], (Reason <> nil) and Reason.Value.StartsWith('baseline_version', True), R3.Raw);
      FRec.Add(IDS[24], R3.Exit = 0, 'the verb RAN, it declined the comparison; exit 2 means it could not run');
      FRec.Add(IDS[25], JCount(R3.Json, 'findings') = 0, '');
    finally
      R3.Json.Free;
    end;
    // case 8: argument errors go to stderr and exit 2
    var Bare: TDLProcResult:= TT3.Go(Fx, ['lint-tree']);
    FRec.Add(IDS[26], Bare.ExitCode = 2, 'exit=' + IntToStr(Bare.ExitCode));
    FRec.Add(IDS[27], TT4s4.Rx(Bare.StdErr, 'needs --unit'), 'asserting on STDOUT would pass for the wrong reason');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4LintTreeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4LintTreeTest.T1TreeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TreeCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4LintTreeTest);

end.
