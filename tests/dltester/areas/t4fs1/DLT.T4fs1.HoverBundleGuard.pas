unit DLT.T4fs1.HoverBundleGuard;

/// <summary>Twin of run_hover_bundle_guard.ps1: draglint/hoverBundle serves everything one hover needs. At the call `W.ApplyDelta(`: bundle.markdown is byte-identical to textDocument/hover, bundle.qname resolves, bundle.model equals `hover --qname --format json` field for field, resolvedCallers equal `query find-callers --resolved` row for row and every row carries the text at its OWN file:line (pointing at the CALL, with an openable path), nameCallers carry their source line. Controls: the orphan (zero resolved callers, still a bundle), the callback reach survives, an intrinsic (Length) gets a real model, and a parameter's usages never leak from another routine.</summary>
/// <remarks>Same 38 checks as the runner (1:1). The runner used one LSP process for hover + bundle and one per control probe; the twin sends the six requests in ONE scripted session (TT4fRpc via TT4s1.Lsp, ids 11..16, stdin from a file, spawned engine) -- the probes are stateless. The CLI comparisons (`hover --qname`, `query find-callers --resolved`) are spawned engines on the same scratch DB. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_bundle_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1HoverBundleGuardTest = class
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
    procedure T1HoverBundleCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Fixture =
    'unit uBundleFix;'#10'interface'#10'type'#10'  TPickPred = function(const AItem: string): Boolean;'#10'  TWorker = class'#10'  public'#10 +
    '    /// <summary>Applies the delta and reports how many rows moved.</summary>'#10'    /// <param name="ADelta">Rows to apply; must not be nil.</param>'#10 +
    '    /// <returns>Number of rows applied.</returns>'#10'    function ApplyDelta(const ADelta: string; ACount: Integer): Integer;'#10'  end;'#10 +
    'function  A_Predicate(const AItem: string): Boolean;'#10'procedure C_Driver;'#10'procedure D_Orphan;'#10'implementation'#10 +
    'function TWorker.ApplyDelta(const ADelta: string; ACount: Integer): Integer;'#10'begin'#10'  Result := ACount;'#10'end;'#10 +
    '{ Reached ONLY by being handed to Choose -- never called. }'#10'function A_Predicate(const AItem: string): Boolean;'#10'begin'#10 +
    '  { An INTRINSIC call, so the guard has one to hover. }'#10'  Result := Length(AItem) > 0;'#10'end;'#10 +
    '{ Neither called nor passed anywhere. THE ZERO CONTROL. }'#10'procedure D_Orphan;'#10'begin'#10'  Writeln(''orphan'');'#10'end;'#10 +
    'procedure Choose(P: TPickPred);'#10'begin'#10'  if Assigned(P) then Writeln(''chosen'');'#10'end;'#10'procedure C_Driver;'#10'var'#10'  W: TWorker;'#10'begin'#10 +
    '  Choose(A_Predicate);'#10'  W := TWorker.Create;'#10'  try'#10'    W.ApplyDelta(''x'', 3);'#10'  finally'#10'    W.Free;'#10'  end;'#10'end;'#10 +
    '{ TWO routines, each with a parameter named `btn`. A parameter cannot be'#10'  referenced outside the routine that declares it, so a usage list for ONE of'#10 +
    '  them must never contain a line from the other. }'#10'procedure FirstOwner(btn: Integer);'#10'var'#10'  FirstFld: Integer;'#10'begin'#10'  FirstFld := btn;'#10'end;'#10 +
    'procedure SecondOwner(btn: Integer);'#10'var'#10'  SecondFld: Integer;'#10'begin'#10'  SecondFld := btn;'#10'end;'#10'end.'#10;
  IdHover = 11;
  IdBundle = 12;
  IdOrphan = 13;
  IdPred = 14;
  IdIntrinsic = 15;
  IdParam = 16;

/// <summary>The array under a bundle member ('' elements when absent).</summary>
function ArrOf(pO: TJSONValue; const pKey: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var V: TJSONValue:= (if pO = nil then nil else pO.FindValue(pKey));
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [E];
end;

/// <summary>The sorted caller|confidence|target keys joined by ';' (the runner's cliKey / bunKey).</summary>
function RowKeys(const pRows: TArray<TJSONValue>): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var R: TJSONValue in pRows do
      L.Add(TT4s1.Str(R, 'caller_qname') + '|' + TT4s1.Str(R, 'confidence') + '|' + TT4s1.Str(R, 'target_qname'));
    L.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer begin Result:= CompareText(pA, pB); end));
    Result:= string.Join(';', L.ToArray);
  finally
    L.Free;
  end;
end;

/// <summary>Negative line numbers (probe absent) become 0 so the request ids stay stable.</summary>
function MaxZ(pN: Integer): Integer;
begin
  Result:= (if pN < 0 then 0 else pN);
end;

/// <summary>The request at a 0-based line and the column of a needle (+ pDelta).</summary>
function ReqAt(const pMethod, pUri: string; pLine, pCol: Integer): TT4fLspReq;
begin
  Result:= TT4fLspReq.Req(pMethod, TT4fRpc.PosParams(pUri, pLine, pCol));
end;

/// <summary>Column of pNeedle in line pLn plus pDelta (0 when the line is absent).</summary>
function ColOf(const pText: string; pLn: Integer; const pNeedle: string; pDelta: Integer): Integer;
begin
  Result:= 0;
  if pLn >= 0 then
    Result:= TT4s1.LineAt(pText, pLn).IndexOf(pNeedle) + pDelta;
end;

/// <summary>The JSON object part of a CLI output (first '{' to last '}'), parsed; nil when none.</summary>
function ObjOf(const pText: string): TJSONValue;
begin
  Result:= nil;
  var A: Integer:= pText.IndexOf('{');
  var B: Integer:= pText.LastIndexOf('}');
  if (A >= 0) and (B > A) then
    Result:= TJSONObject.ParseJSONValue(pText.Substring(A, B - A + 1));
end;

/// <summary>The rows of `query find-callers --name N --resolved --json` (first '[' to last ']').</summary>
function CliResolved(pFx: TC4Fx; const pName: string): TJSONArray;
begin
  Result:= nil;
  var T: string:= TT3.Go(pFx, ['query', 'find-callers', '--name', pName, '--resolved', '--json', '--db', pFx.Db]).StdOut;
  var A: Integer:= T.IndexOf('[');
  var B: Integer:= T.LastIndexOf(']');
  if (A >= 0) and (B > A) then
  begin
    var J: TJSONValue:= TJSONObject.ParseJSONValue(T.Substring(A, B - A + 1));
    if J is TJSONArray then
      Result:= TJSONArray(J)
    else
      J.Free;
  end;
end;

procedure TDLT4fs1HoverBundleGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs1-hbg');
  var CliHover: TJSONValue:= nil;
  var CliRows: TJSONArray:= nil;
  var R: TT4fRpcResult:= nil;
  try
    Fx.Put('src\uBundleFix.pas', Fixture);
    FRec.Add('built the fixture index', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var Src: string:= Fx.Text('src\uBundleFix.pas');
    var Uri: string:= 'file:///' + Fx.P('src\uBundleFix.pas').Replace('\', '/');
    var CallLine: Integer:= TT4s1.Line0(Src, 'W.ApplyDelta(');
    var CallCol: Integer:= ColOf(Src, CallLine, 'ApplyDelta', 4);
    FRec.Add('located the "W.ApplyDelta(" probe', CallLine >= 0, 'line0=' + IntToStr(CallLine) + ' col0=' + IntToStr(CallCol));
    var OrphanLine: Integer:= TT4s1.Line0(Src, 'procedure D_Orphan;');
    var PredLine: Integer:= TT4s1.Line0(Src, 'function A_Predicate(const AItem: string): Boolean;');
    var IntrLine: Integer:= TT4s1.Line0(Src, 'Result := Length(AItem) > 0;');
    var FLine: Integer:= TT4s1.Line0(Src, 'FirstFld := btn;');
    var SecondLine0: Integer:= TT4s1.Line0(Src, 'SecondFld := btn;');
    var Reqs: TArray<TT4fLspReq>:= [ReqAt('textDocument/hover', Uri, MaxZ(CallLine), CallCol), ReqAt('draglint/hoverBundle', Uri, MaxZ(CallLine), CallCol),
      ReqAt('draglint/hoverBundle', Uri, MaxZ(OrphanLine), ColOf(Src, OrphanLine, 'D_Orphan', 3)),
      ReqAt('draglint/hoverBundle', Uri, MaxZ(PredLine), ColOf(Src, PredLine, 'A_Predicate', 3)),
      ReqAt('draglint/hoverBundle', Uri, MaxZ(IntrLine), ColOf(Src, IntrLine, 'Length', 3)),
      ReqAt('draglint/hoverBundle', Uri, MaxZ(FLine), ColOf(Src, FLine, ':= btn', 4))];
    R:= TT4s1.Lsp(Fx, Reqs);
    var HoverV: TJSONValue:= R.ResultOf(IdHover);
    var HoverMd: string:= '<no-hover>';
    if HoverV is TJSONObject then
      HoverMd:= TT4s1.Str(TJSONObject(HoverV).GetValue('contents'), 'value');
    FRec.Add('textDocument/hover still answers', (HoverMd <> '<no-hover>') and (HoverMd <> ''), 'len=' + IntToStr(Length(HoverMd)));
    var Bundle: TJSONValue:= R.ResultOf(IdBundle);
    if not (Bundle is TJSONObject) then  // dl:ok is-not-operator@a27e -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
      Bundle:= nil;
    FRec.Add('draglint/hoverBundle answers at all', Bundle <> nil, '<no-reply at all>');
    if Bundle <> nil then
    begin
      FRec.Add('bundle.markdown is byte-identical to textDocument/hover', TT4s1.Str(Bundle, 'markdown') = HoverMd,
        'bundle=' + IntToStr(Length(TT4s1.Str(Bundle, 'markdown'))) + ' hover=' + IntToStr(Length(HoverMd)));
      FRec.Add('bundle.qname resolved to the method', TRegEx.IsMatch(TT4s1.Str(Bundle, 'qname'), 'TWorker\.ApplyDelta', [roIgnoreCase]), 'qname=' + TT4s1.Str(Bundle, 'qname'));
      CliHover:= ObjOf(TT3.Go(Fx, ['hover', '--qname', TT4s1.Str(Bundle, 'qname'), '--db', Fx.Db, '--format', 'json']).StdOut);
      FRec.Add('CLI hover --format json parsed', CliHover <> nil);
      if CliHover <> nil then
      begin
        var Model: TJSONValue:= Bundle.FindValue('model');
        for var F: string in ['qname', 'kind', 'signature', 'unit', 'def_line', 'return_type'] do
          FRec.Add('model.' + F + ' matches the CLI', TT4s1.Str(CliHover, F) = TT4s1.Str(Model, F),
            'cli=''' + TT4s1.Str(CliHover, F) + ''' bundle=''' + TT4s1.Str(Model, F) + '''');
        FRec.Add('model.params count matches the CLI', Length(ArrOf(CliHover, 'params')) = Length(ArrOf(Model, 'params')),
          'cli=' + IntToStr(Length(ArrOf(CliHover, 'params'))) + ' bundle=' + IntToStr(Length(ArrOf(Model, 'params'))));
      end;
      CliRows:= CliResolved(Fx, 'ApplyDelta');
      var CliRes: TArray<TJSONValue>:= nil;
      if CliRows <> nil then
        for var E: TJSONValue in CliRows do
          CliRes:= CliRes + [E];
      var BunRes: TArray<TJSONValue>:= ArrOf(Bundle, 'resolvedCallers');
      FRec.Add('resolvedCallers count matches find-callers --resolved', Length(CliRes) = Length(BunRes), 'cli=' + IntToStr(Length(CliRes)) + ' bundle=' + IntToStr(Length(BunRes)));
      FRec.Add('resolvedCallers rows match the CLI row-for-row', RowKeys(CliRes) = RowKeys(BunRes), 'cli=''' + RowKeys(CliRes) + ''' bundle=''' + RowKeys(BunRes) + '''');
      var Bad: string:= '';
      for var Row: TJSONValue in BunRes do
      begin
        var RowLine: Integer:= StrToIntDef(TT4s1.Str(Row, 'line'), 0);
        var Who: string:= TT4s1.Str(Row, 'caller_qname');
        var Rf: string:= TT4s1.Str(Row, 'file');
        if RowLine = 0 then begin Bad:= Bad + ' | row ' + Who + ' has no line at all'; Continue; end;  // dl:ok multiple-statements-per-line@5f8b -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
        if not TFile.Exists(Rf) then begin Bad:= Bad + ' | row ' + Who + ' names a missing file ''' + Rf + ''''; Continue; end;  // dl:ok multiple-statements-per-line@36de -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
        var RL: TArray<string>:= TFile.ReadAllText(Rf).Replace(#13#10, #10).Split([#10]);
        var Want: string:= '';
        if (RowLine >= 1) and (RowLine <= Length(RL)) then  // dl:ok manual-inrange@ca78 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
          Want:= RL[RowLine - 1].Trim;
        if TT4s1.Str(Row, 'code').Trim = '' then
          Bad:= Bad + ' | row ' + Who + ' code is EMPTY (line ' + IntToStr(RowLine) + ' reads ''' + Want + ''')'
        else if TT4s1.Str(Row, 'code') <> Want then
          Bad:= Bad + ' | row ' + Who + ' code=''' + TT4s1.Str(Row, 'code') + ''' but ' + IntToStr(RowLine) + ' reads ''' + Want + '''';
      end;
      FRec.Add('every resolvedCallers row carries the text at its OWN file:line', Bad = '', Bad);
      FRec.Add('CONTROL: there WERE resolved rows to check', Length(BunRes) > 0, 'count=' + IntToStr(Length(BunRes)));
      var Drv: TJSONValue:= nil;
      for var Row: TJSONValue in BunRes do
        if (Drv = nil) and TRegEx.IsMatch(TT4s1.Str(Row, 'caller_qname'), 'C_Driver', [roIgnoreCase]) then
          Drv:= Row;
      FRec.Add('a resolved row points at the CALL, not the caller routine header', (Drv <> nil) and TRegEx.IsMatch(TT4s1.Str(Drv, 'code'), 'ApplyDelta', [roIgnoreCase]),
        'code=''' + (if Drv <> nil then TT4s1.Str(Drv, 'code') else '<no C_Driver row>') + '''');
      FRec.Add('a resolved row names a full, openable path', (Drv <> nil) and TPath.IsPathRooted(TT4s1.Str(Drv, 'file')), 'file=''' + (if Drv <> nil then TT4s1.Str(Drv, 'file') else '') + '''');
      var BunName: TArray<TJSONValue>:= ArrOf(Bundle, 'nameCallers');
      FRec.Add('nameCallers is non-empty for a called method', Length(BunName) > 0, 'count=' + IntToStr(Length(BunName)));
      var WithCode: Integer:= 0;
      for var Row: TJSONValue in BunName do
        if TRegEx.IsMatch(TT4s1.Str(Row, 'code'), 'ApplyDelta', [roIgnoreCase]) then
          Inc(WithCode);
      FRec.Add('a nameCallers row carries its own source line', WithCode > 0, 'first=''' + (if Length(BunName) > 0 then TT4s1.Str(BunName[0], 'code') else '') + '''');
    end;
    // controls
    var Ob: TJSONValue:= R.ResultOf(IdOrphan);
    FRec.Add('CONTROL: the orphan still produces a bundle', Ob is TJSONObject);
    FRec.Add('CONTROL: the orphan has ZERO resolved callers', (Ob is TJSONObject) and (Length(ArrOf(Ob, 'resolvedCallers')) = 0));
    FRec.Add('CONTROL: the orphan still resolved a qname', (Ob is TJSONObject) and TRegEx.IsMatch(TT4s1.Str(Ob, 'qname'), 'D_Orphan', [roIgnoreCase]));
    var Pb: TJSONValue:= R.ResultOf(IdPred);
    FRec.Add('CONTROL: the callback-reached routine produces a bundle', Pb is TJSONObject);
    var Cb: Integer:= 0;
    for var Row: TJSONValue in ArrOf(Pb, 'resolvedCallers') do
      if TT4s1.Str(Row, 'confidence') = 'callback' then
        Inc(Cb);
    FRec.Add('CONTROL: the callback reach survives into the bundle', Cb > 0);
    var Ib: TJSONValue:= R.ResultOf(IdIntrinsic);
    var IModel: TJSONValue:= (if Ib is TJSONObject then Ib.FindValue('model') else nil);
    FRec.Add('CONTROL: hovering an intrinsic produces a bundle', Ib is TJSONObject);
    FRec.Add('INTRINSIC: the model is NOT null', (IModel is TJSONObject), 'model:null -> the plugin shows the uncoloured string popup');
    FRec.Add('INTRINSIC: kind is reported', TT4s1.Str(IModel, 'kind') = 'intrinsic', 'kind=''' + TT4s1.Str(IModel, 'kind') + '''');
    FRec.Add('INTRINSIC: qname names the System unit', TT4s1.Str(IModel, 'qname') = 'System.Length', 'qname=''' + TT4s1.Str(IModel, 'qname') + '''');
    FRec.Add('INTRINSIC: the parameter list is carried', TT4s1.Str(IModel, 'signature').StartsWith('('), 'signature=''' + TT4s1.Str(IModel, 'signature') + '''');
    FRec.Add('INTRINSIC: the return type is carried', TT4s1.Str(IModel, 'return_type') = 'Integer', 'return_type=''' + TT4s1.Str(IModel, 'return_type') + '''');
    FRec.Add('INTRINSIC: markdown is still returned', TRegEx.IsMatch(TT4s1.Str(Ib, 'markdown'), 'intrinsic', [roIgnoreCase]), 'markdown=''' + TT4s1.Str(Ib, 'markdown') + '''');
    FRec.Add('located the parameter probe', FLine >= 0, 'line0=' + IntToStr(FLine));
    var P2: TJSONValue:= R.ResultOf(IdParam);
    FRec.Add('CONTROL: hovering a parameter produces a bundle', P2 is TJSONObject);
    FRec.Add('PARAM: the parameter itself resolved', (P2 is TJSONObject) and TRegEx.IsMatch(TT4s1.Str(P2, 'qname'), 'FirstOwner\.btn', [roIgnoreCase]), 'qname=''' + TT4s1.Str(P2, 'qname') + '''');
    var Leaked: Integer:= 0;
    var AllRows: TArray<TJSONValue>:= ArrOf(P2, 'nameCallers') + ArrOf(P2, 'resolvedCallers');
    for var Row: TJSONValue in AllRows do
      if StrToIntDef(TT4s1.Str(Row, 'line'), -1) = SecondLine0 + 1 then
        Inc(Leaked);
    FRec.Add('PARAM: no usage row comes from the OTHER routine', Leaked = 0, 'otherRoutineLine=' + IntToStr(SecondLine0 + 1));
  finally
    CliRows.Free;
    CliHover.Free;
    R.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs1HoverBundleGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1HoverBundleGuardTest.T1HoverBundleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HoverBundleCheck', ['built the fixture index', 'located the "W.ApplyDelta(" probe', 'textDocument/hover still answers',
    'draglint/hoverBundle answers at all', 'bundle.markdown is byte-identical to textDocument/hover', 'bundle.qname resolved to the method',
    'CLI hover --format json parsed', 'model.qname matches the CLI', 'model.kind matches the CLI', 'model.signature matches the CLI',
    'model.unit matches the CLI', 'model.def_line matches the CLI', 'model.return_type matches the CLI', 'model.params count matches the CLI',
    'resolvedCallers count matches find-callers --resolved', 'resolvedCallers rows match the CLI row-for-row',
    'every resolvedCallers row carries the text at its OWN file:line', 'CONTROL: there WERE resolved rows to check',
    'a resolved row points at the CALL, not the caller routine header', 'a resolved row names a full, openable path',
    'nameCallers is non-empty for a called method', 'a nameCallers row carries its own source line', 'CONTROL: the orphan still produces a bundle',
    'CONTROL: the orphan has ZERO resolved callers', 'CONTROL: the orphan still resolved a qname', 'CONTROL: the callback-reached routine produces a bundle',
    'CONTROL: the callback reach survives into the bundle', 'CONTROL: hovering an intrinsic produces a bundle', 'INTRINSIC: the model is NOT null',
    'INTRINSIC: kind is reported', 'INTRINSIC: qname names the System unit', 'INTRINSIC: the parameter list is carried',
    'INTRINSIC: the return type is carried', 'INTRINSIC: markdown is still returned', 'located the parameter probe',
    'CONTROL: hovering a parameter produces a bundle', 'PARAM: the parameter itself resolved', 'PARAM: no usage row comes from the OTHER routine']);
  TDUnitX.RegisterTestFixture(TDLT4fs1HoverBundleGuardTest);

end.
