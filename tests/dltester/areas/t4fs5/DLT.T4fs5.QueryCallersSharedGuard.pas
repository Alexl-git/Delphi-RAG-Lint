unit DLT.T4fs5.QueryCallersSharedGuard;

/// <summary>Twin of run_query_callers_shared_guard.ps1: `query find-callers --resolved` renders the SAME text and the SAME JSON after its computation moved into DRagLint.Query.Callers -- per-target headers, [callback] rows without a header, the orphan control (0 caller(s), exit 1), the pinned JSON key order ending in `resolution`, and the two overloads of Pick resolving certain to two distinct targets.</summary>
/// <remarks>Same 20 checks as the runner (1:1; the runner's conditional json checks are recorded as FAIL here when their precondition is missing). Spawned CLI calls on a scratch fixture DB (stdout only, as the runner's 2$null); the runner was listed lsp/serve-blocked by a keyword match only. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_callers_shared_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5QueryCallersSharedGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the CLI calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1QueryCallersSharedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Fixture =
    'unit uSharedCallers;'#10#10'interface'#10#10'type'#10'  TPickPred = function(const AItem: string): Boolean;'#10#10'  TWorker = class'#10'  public'#10 +
    '    function ApplyDelta(const ADelta: string; ACount: Integer): Integer;'#10'    function Pick(const AName: string): Integer; overload;'#10 +
    '    function Pick(AIndex: Integer): Integer; overload;'#10'  end;'#10#10'function  A_Predicate(const AItem: string): Boolean;'#10'procedure C_Driver;'#10'procedure D_Orphan;'#10#10 +
    'implementation'#10#10'function TWorker.ApplyDelta(const ADelta: string; ACount: Integer): Integer;'#10'begin'#10'  Result := ACount;'#10'end;'#10#10 +
    'function TWorker.Pick(const AName: string): Integer;'#10'begin'#10'  Result := Length(AName);'#10'end;'#10#10'function TWorker.Pick(AIndex: Integer): Integer;'#10'begin'#10 +
    '  Result := AIndex;'#10'end;'#10#10'function A_Predicate(const AItem: string): Boolean;'#10'begin'#10'  Result := AItem <> '''';'#10'end;'#10#10'procedure D_Orphan;'#10'begin'#10 +
    '  Writeln(''orphan'');'#10'end;'#10#10'procedure Choose(P: TPickPred);'#10'begin'#10'  if Assigned(P) then Writeln(''chosen'');'#10'end;'#10#10'procedure C_Driver;'#10'var'#10 +
    '  W: TWorker;'#10'begin'#10'  Choose(A_Predicate);'#10'  W := TWorker.Create;'#10'  try'#10'    W.ApplyDelta(''x'', 3);'#10'    W.Pick(''a'');'#10'    W.Pick(1);'#10 +
    '  finally'#10'    W.Free;'#10'  end;'#10'end;'#10#10'end.'#10;

/// <summary>`query find-callers --name pName --resolved [--json]` stdout.</summary>
function Callers(pFx: TC4Fx; const pName: string; pJson: Boolean; out pExit: Integer): string;
begin
  var R: TDLProcResult;
  if pJson then
    R:= TT3.Go(pFx, ['query', 'find-callers', '--name', pName, '--resolved', '--json', '--db', TT4fDb.Guard(pFx.Db)])
  else
    R:= TT3.Go(pFx, ['query', 'find-callers', '--name', pName, '--resolved', '--db', TT4fDb.Guard(pFx.Db)]);
  pExit:= R.ExitCode;
  Result:= R.StdOut;
end;

/// <summary>The runner's ResolvedJson: the first '[' .. last ']' span of the output; '' when none.</summary>
function ArrayText(const pRaw: string): string;
begin
  Result:= TRegEx.Match(pRaw, '\[.*\]', [roSingleLine]).Value;
end;

procedure TDLT4fs5QueryCallersSharedGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-qcallers');
  try
    Fx.Put('src\uSharedCallers.pas', Fixture);
    TT4s1.Idx(Fx, Fx.P('src'), '');
    var Ex: Integer;
    var Txt: string:= Callers(Fx, 'ApplyDelta', False, Ex);
    FRec.Add('text: the target header is printed', TRegEx.IsMatch(Txt, 'TWorker\.ApplyDelta:'), 'got: ' + Txt.Trim);
    FRec.Add('text: the caller is listed with a confidence tag', TRegEx.IsMatch(Txt, 'C_Driver\s+\(.*\)\s+\[(certain|ambiguous)\]'), 'got: ' + Txt.Trim);
    var CbTxt: string:= Callers(Fx, 'A_Predicate', False, Ex);
    FRec.Add('CONTROL: the callback reach is still marked [callback]', TRegEx.IsMatch(CbTxt, '\[callback\]'), 'got: ' + CbTxt.Trim);
    FRec.Add('text: a callback row is printed WITHOUT a target header', not TRegEx.IsMatch(CbTxt, '(?m)^\s+A_Predicate:'), 'got: ' + CbTxt.Trim);
    var OrphanTxt: string:= Callers(Fx, 'D_Orphan', False, Ex);
    FRec.Add('CONTROL: the orphan reports 0 caller(s)', TRegEx.IsMatch(OrphanTxt, '0 caller\(s\)'), 'got: ' + OrphanTxt.Trim);
    FRec.Add('CONTROL: the orphan exits 1', Ex = 1, 'exit=' + IntToStr(Ex));
    var JsonRaw: string:= ArrayText(Callers(Fx, 'ApplyDelta', True, Ex));
    FRec.Add('json: a balanced array is emitted', JsonRaw <> '');
    var J: TJSONValue:= TJSONObject.ParseJSONValue(JsonRaw);
    try
      var Rows: TArray<TJSONValue>:= nil;
      if J is TJSONArray then
        for var V: TJSONValue in TJSONArray(J) do
          Rows:= Rows + [V];
      FRec.Add('json: exactly one resolved caller', Length(Rows) = 1, 'count=' + IntToStr(Length(Rows)));
      var R: TJSONValue:= (if Length(Rows) >= 1 then Rows[0] else nil);
      FRec.Add('json: caller_qname is the calling routine', TT4s1.Str(R, 'caller_qname').Contains('C_Driver'), 'got=' + TT4s1.Str(R, 'caller_qname'));
      FRec.Add('json: target_qname is the resolved target', TRegEx.IsMatch(TT4s1.Str(R, 'target_qname'), 'TWorker\.ApplyDelta'), 'got=' + TT4s1.Str(R, 'target_qname'));
      FRec.Add('json: file is file-name-only, not a path', (R <> nil) and not TRegEx.IsMatch(TT4s1.Str(R, 'file'), '[\\/]') and TT4s1.Str(R, 'file').EndsWith('.pas', True), 'got=' + TT4s1.Str(R, 'file'));
      FRec.Add('json: a line is present when the enclosing symbol is known', StrToIntDef(TT4s1.Str(R, 'line'), 0) > 0, 'got=' + TT4s1.Str(R, 'line'));
      FRec.Add('json: resolution is derived from the edge confidence (certain -> exact)', (R <> nil) and ((TT4s1.Str(R, 'confidence') <> 'certain') or (TT4s1.Str(R, 'resolution') = 'exact')),
        'confidence=' + TT4s1.Str(R, 'confidence') + ' resolution=' + TT4s1.Str(R, 'resolution'));
    finally
      J.Free;
    end;
    FRec.Add('json: key order is caller_qname,file,confidence,target_qname[,line][,caller_line][,mode],resolution',
      TRegEx.IsMatch(JsonRaw, '"caller_qname"[\s\S]*?"file"[\s\S]*?"confidence"[\s\S]*?"target_qname"[\s\S]*?"resolution":\s*"(exact|ambiguous|external|name-only)"\s*\}'), 'key order changed');
    var OvTxt: string:= Callers(Fx, 'Pick', False, Ex);
    var OvRows: Integer:= TRegEx.Matches(OvTxt, '(?m)^\s+\S*C_Driver\s+\(').Count;
    var OvHeaders: Integer:= TRegEx.Matches(OvTxt, '(?m)^\s+\S*TWorker\.Pick:\s*$').Count;
    var OvCertain: Integer:= TRegEx.Matches(OvTxt, '(?m)^\s+\S*C_Driver\s+\(.*\[certain\]').Count;
    FRec.Add('OVERLOADS: both call sites are reported', OvRows = 2, 'rows=' + IntToStr(OvRows) + ' in: ' + OvTxt.Trim);
    FRec.Add('OVERLOADS: headers match the number of TARGETS that have callers', OvHeaders = 2,
      'headers=' + IntToStr(OvHeaders) + ' (2 = one per overload since rb5-ovl 63096549; 1 = runs merged by name, or the resolver collapsed the overloads again)');
    FRec.Add('OVERLOADS: both literal-argument call sites resolve certain (argument shape)', OvCertain = 2, 'certain=' + IntToStr(OvCertain));
    var OvJ: TJSONValue:= TJSONObject.ParseJSONValue(ArrayText(Callers(Fx, 'Pick', True, Ex)));
    try
      FRec.Add('OVERLOADS: both call sites survive into json', (OvJ is TJSONArray) and (TJSONArray(OvJ).Count = 2), 'count=' + (if OvJ is TJSONArray then IntToStr(TJSONArray(OvJ).Count) else '<none>'));
    finally
      OvJ.Free;
    end;
    var CbJ: TJSONValue:= TJSONObject.ParseJSONValue(ArrayText(Callers(Fx, 'A_Predicate', True, Ex)));
    try
      var CbLine: Integer:= 0;
      var CbCount: Integer:= 0;
      if CbJ is TJSONArray then
        for var V: TJSONValue in TJSONArray(CbJ) do
          if TT4s1.Str(V, 'confidence') = 'callback' then
          begin
            if CbCount = 0 then
              CbLine:= StrToIntDef(TT4s1.Str(V, 'line'), 0);
            Inc(CbCount);
          end;
      FRec.Add('CONTROL json: the callback row survives with confidence=callback', CbCount > 0);
      FRec.Add('CONTROL json: the callback row carries its call-site line', CbLine > 0, 'line=' + IntToStr(CbLine));
    finally
      CbJ.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5QueryCallersSharedGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5QueryCallersSharedGuardTest.T1QueryCallersSharedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1QueryCallersSharedCheck', ['text: the target header is printed', 'text: the caller is listed with a confidence tag', 'CONTROL: the callback reach is still marked [callback]',
    'text: a callback row is printed WITHOUT a target header', 'CONTROL: the orphan reports 0 caller(s)', 'CONTROL: the orphan exits 1', 'json: a balanced array is emitted',
    'json: exactly one resolved caller', 'json: caller_qname is the calling routine', 'json: target_qname is the resolved target', 'json: file is file-name-only, not a path',
    'json: a line is present when the enclosing symbol is known', 'json: resolution is derived from the edge confidence (certain -> exact)',
    'json: key order is caller_qname,file,confidence,target_qname[,line][,caller_line][,mode],resolution', 'OVERLOADS: both call sites are reported',
    'OVERLOADS: headers match the number of TARGETS that have callers', 'OVERLOADS: both literal-argument call sites resolve certain (argument shape)',
    'OVERLOADS: both call sites survive into json', 'CONTROL json: the callback row survives with confidence=callback', 'CONTROL json: the callback row carries its call-site line']);
  TDUnitX.RegisterTestFixture(TDLT4fs5QueryCallersSharedGuardTest);

end.
