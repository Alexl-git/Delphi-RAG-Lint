unit DLT.T4fs1.ForwardStubIsNotAClass;

/// <summary>Twin of run_forward_stub_is_not_a_class.ps1 (spec 2026-09-17, owner ruling 2026-09-16): a forward declaration is NOT a class. Case A `query --exact` folds the stub into the real declaration (class, interface, lone stub, empty class, --qname, text, and the RED CONTROL index without the real TFoo), case B hover (CLI json and LSP: lead line on the stub, none on the real declaration, a use before the declaration hovers the real one), case C lint-all too-many-children fires once on the real TFoo, case D outline lists both rows and tags the stub (json and text), case E completion offers the real TFoo once.</summary>
/// <remarks>Same 47 checks as the runner (1:1; the runner's names that carry a line number lose the number). The runner used C:\TEMP\draglint_fwdstub_guard_PID (bare C:\TEMP); the twin uses a TC4Fx scratch folder. The five LSP probes of cases B and E run in two scripted sessions (TT4fRpc, stdin from a file, spawned engine): one on the fixture index (4 hovers), one on the probe index (2 completions) -- every probe is stateless. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_forward_stub_is_not_a_class.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1ForwardStubIsNotAClassTest = class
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
    procedure T1ForwardStubCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Head =
    'unit fwstub;'#10'interface'#10'type'#10'  TFoo = class;'#10'  IFoo = interface;'#10'  TOnlyStub = class;'#10'  TEmpty = class end;'#10'  TConsumer = class'#10 +
    '  private'#10'    FOwner: TFoo;'#10'  public'#10'    property Owner: TFoo read FOwner;'#10'  end;'#10;
  RealFoo =
    '  TFoo = class(TObject)'#10'  private'#10'    FValue: Integer;'#10'  public'#10'    procedure Bump;'#10'    property Value: Integer read FValue;'#10'  end;'#10;
  RealIFoo = '  IFoo = interface'#10'    [''{5D1B2C3E-0F47-4A8B-9C2D-1E3F4A5B6C7D}'']'#10'    procedure Ping;'#10'  end;'#10;
  Tail = 'implementation'#10'procedure TFoo.Bump;'#10'begin'#10'  Inc(FValue);'#10'end;'#10'end.'#10;
  RedTail = 'implementation'#10'end.'#10;
  Probe = 'unit fwprobe;'#10'interface'#10'uses fwstub;'#10'implementation'#10'procedure Probe;'#10'var'#10'  X: TFoo;'#10'begin'#10'  X:= TFo'#10'  X:= TOnly'#10'end;'#10'end.'#10;
  KidCount = 11;
  IdHStub = 11;
  IdHReal = 12;
  IdHCons = 13;
  IdHOnly = 14;
  IdCFoo = 11;
  IdCOnly = 12;

/// <summary>Rows of the first '[' .. last ']' of a CLI output (the runner's ParseJsonArray); empty when none. The parsed document is owned by pKeep.</summary>
function ParseRows(pKeep: TObjectList<TJSONValue>; const pRaw: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var A: Integer:= pRaw.IndexOf('[');
  var B: Integer:= pRaw.LastIndexOf(']');
  if (A < 0) or (B < A) then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pRaw.Substring(A, B - A + 1));
  if J = nil then
    Exit;
  pKeep.Add(J);
  if J is TJSONArray then
    for var E: TJSONValue in TJSONArray(J) do
      Result:= Result + [E];
end;

/// <summary>The rows of a result with qualified_name (or qname) pName.</summary>
function Named(const pRows: TArray<TJSONValue>; const pKey, pName: string): TArray<TJSONValue>;
begin
  Result:= nil;
  for var R: TJSONValue in pRows do
    if TT4s1.Str(R, pKey) = pName then
      Result:= Result + [R];
end;

/// <summary>forward_line absent or 0 (the runner's null-or-zero test).</summary>
function NoForward(pRow: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (TT4s1.Str(pRow, pKey) = '') or (TT4s1.Str(pRow, pKey) = '0');
end;

/// <summary>The hover text of request pId: '' for a null result, '&lt;no-reply&gt;' when it never answered.</summary>
function HoverVal(pR: TT4fRpcResult; pId: Integer): string;
begin
  if pR.Response(pId) = nil then
    Exit('<no-reply>');
  if pR.IsNullResult(pId) then
    Exit('');
  Result:= TT4s1.Str(TJSONObject(pR.ResultOf(pId)).GetValue('contents'), 'value');
end;

/// <summary>The labels of a completion response (items or a bare array); '&lt;no-reply&gt;' when it never answered.</summary>
function Labels(pR: TT4fRpcResult; pId: Integer): TArray<string>;
begin
  Result:= nil;
  if pR.Response(pId) = nil then
    begin
      Result:= ['<no-reply>'];
      Exit;
    end;
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is TJSONObject then
    V:= TJSONObject(V).GetValue('items');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [TT4s1.Str(E, 'label')];
end;

/// <summary>How many labels equal pName (case-insensitive, PowerShell -eq).</summary>
function CountOf(const pL: TArray<string>; const pName: string): Integer;
begin
  Result:= 0;
  for var S: string in pL do
    if SameText(S, pName) then
      Inc(Result);
end;

/// <summary>The request of a position probe at the column of pNeedle inside line pLn1 (1-based) plus pDelta.</summary>
function HoverReq(const pUri, pText: string; pLn1: Integer; const pNeedle: string; pDelta: Integer): TT4fLspReq;
begin
  Result:= TT4fLspReq.Req('textDocument/hover', TT4fRpc.PosParams(pUri, pLn1 - 1, TT4s1.LineAt(pText, pLn1 - 1).IndexOf(pNeedle) + pDelta));
end;

procedure TDLT4fs1ForwardStubIsNotAClassTest.SetupFixture;  // dl:ok cyclomatic-complexity@f106 -- REVIEWED 2026-12-06 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs1-fws');
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    var Kids: string:= '';
    for var I: Integer:= 1 to KidCount do
      Kids:= Kids + '  TKid' + IntToStr(I) + ' = class(TFoo)'#10'  end;'#10;
    var Fixture: string:= Head + RealFoo + RealIFoo + Kids + Tail;
    Fx.Put('src\fwstub.pas', Fixture);
    Fx.Put('src_red\fwstub.pas', Head + RealIFoo + RedTail);
    var StubLine: Integer:= TT4s1.LineOf(Fixture, 'TFoo = class;');
    var RealLine: Integer:= TT4s1.LineOf(Fixture, 'TFoo = class(TObject)');
    var IStubLine: Integer:= TT4s1.LineOf(Fixture, 'IFoo = interface;');
    var IRealLine: Integer:= -1;
    var FL: TArray<string>:= Fixture.Split([#10]);
    for var I: Integer:= 0 to High(FL) do
      if (IRealLine < 0) and (FL[I].Trim = 'IFoo = interface') then
        IRealLine:= I + 1;
    var OnlyStubLine: Integer:= TT4s1.LineOf(Fixture, 'TOnlyStub = class;');
    var EmptyLine: Integer:= TT4s1.LineOf(Fixture, 'TEmpty = class end;');
    var ConsumerLine: Integer:= TT4s1.LineOf(Fixture, 'FOwner: TFoo;');
    FRec.Add('fixture anchors located', (StubLine > 0) and (RealLine > StubLine) and (IStubLine > 0) and (IRealLine > IStubLine) and (OnlyStubLine > 0) and (EmptyLine > 0),  // dl:ok boolean-expression-complexity@4a3a -- REVIEWED 2026-12-06 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
      Format('stub=%d real=%d istub=%d ireal=%d only=%d empty=%d', [StubLine, RealLine, IStubLine, IRealLine, OnlyStubLine, EmptyLine]));
    var Db: string:= Fx.P('fw.sqlite');
    var DbRed: string:= Fx.P('fw_red.sqlite');
    TT4s1.Idx(Fx, Fx.P('src'), Db);
    TT4s1.Idx(Fx, Fx.P('src_red'), DbRed);
    FRec.Add('both indexes built', TFile.Exists(Db) and TFile.Exists(DbRed));
    // ---- CASE A
    var Foo: TArray<TJSONValue>:= Named(ParseRows(Keep, TT3.Go(Fx, ['query', '--name', 'TFoo', '--exact', '--json', '--db', Db]).StdOut), 'qualified_name', 'fwstub.TFoo');
    FRec.Add('S1: exactly ONE fwstub.TFoo row', Length(Foo) = 1, 'rows=' + IntToStr(Length(Foo)));
    FRec.Add('S1: the row is the REAL declaration', (Length(Foo) >= 1) and (TT4s1.Str(Foo[0], 'start_line') = IntToStr(RealLine)), 'real=' + IntToStr(RealLine));
    FRec.Add('S1: forward_line = the stub''s line', (Length(Foo) >= 1) and (TT4s1.Str(Foo[0], 'forward_line') = IntToStr(StubLine)), 'stub=' + IntToStr(StubLine));
    FRec.Add('S1: heritage survives (it is the real row)', (Length(Foo) >= 1) and (TT4s1.Str(Foo[0], 'heritage') = 'TObject'));  // dl:ok duplicate-code@0d18 -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
    var IFoo: TArray<TJSONValue>:= Named(ParseRows(Keep, TT3.Go(Fx, ['query', '--name', 'IFoo', '--exact', '--json', '--db', Db]).StdOut), 'qualified_name', 'fwstub.IFoo');
    FRec.Add('S7: exactly ONE fwstub.IFoo row', Length(IFoo) = 1, 'rows=' + IntToStr(Length(IFoo)));
    FRec.Add('S7: kind interface, the real row', (Length(IFoo) >= 1) and (TT4s1.Str(IFoo[0], 'kind') = 'interface') and (TT4s1.Str(IFoo[0], 'start_line') = IntToStr(IRealLine)));
    FRec.Add('S7: forward_line = the interface stub''s line', (Length(IFoo) >= 1) and (TT4s1.Str(IFoo[0], 'forward_line') = IntToStr(IStubLine)));
    var Only: TArray<TJSONValue>:= ParseRows(Keep, TT3.Go(Fx, ['query', '--name', 'TOnlyStub', '--exact', '--json', '--db', Db]).StdOut);
    FRec.Add('S2 POSITIVE CONTROL: lone TOnlyStub returned once, as a class', (Length(Only) = 1) and (TT4s1.Str(Only[0], 'kind') = 'class'), 'rows=' + IntToStr(Length(Only)));
    FRec.Add('S2: no forward_line on a lone stub', (Length(Only) >= 1) and NoForward(Only[0], 'forward_line'));
    var Empty: TArray<TJSONValue>:= ParseRows(Keep, TT3.Go(Fx, ['query', '--name', 'TEmpty', '--exact', '--json', '--db', Db]).StdOut);
    FRec.Add('S3 POSITIVE CONTROL: TEmpty returned once, as a class', (Length(Empty) = 1) and (TT4s1.Str(Empty[0], 'kind') = 'class'), 'rows=' + IntToStr(Length(Empty)));
    FRec.Add('S3: no forward_line on an empty class', (Length(Empty) >= 1) and NoForward(Empty[0], 'forward_line'));
    var Q: TArray<TJSONValue>:= Named(ParseRows(Keep, TT3.Go(Fx, ['query', '--qname', 'fwstub.TFoo', '--exact', '--json', '--db', Db]).StdOut), 'qualified_name', 'fwstub.TFoo');
    FRec.Add('S1 via --qname: one row, the real one, forward_line set', (Length(Q) = 1) and (TT4s1.Str(Q[0], 'start_line') = IntToStr(RealLine)) and (TT4s1.Str(Q[0], 'forward_line') = IntToStr(StubLine)), 'rows=' + IntToStr(Length(Q)));
    var Txt: string:= TT3.Go(Fx, ['query', '--name', 'TFoo', '--exact', '--db', Db]).StdOut;
    var FooLines: TArray<string>:= nil;
    for var L: string in Txt.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(L, '\bfwstub\.TFoo\b', [roIgnoreCase]) and not TRegEx.IsMatch(L, 'fwstub\.TFoo\.', [roIgnoreCase]) then
        FooLines:= FooLines + [L];
    FRec.Add('text: one fwstub.TFoo row', Length(FooLines) = 1, 'rows=' + IntToStr(Length(FooLines)));
    FRec.Add('text: row ends with ''forward at line N place=project''', (Length(FooLines) >= 1) and TRegEx.IsMatch(FooLines[0], 'forward at line ' + IntToStr(StubLine) + ' place=project\s*$', [roIgnoreCase]),
      'got: [' + (if Length(FooLines) >= 1 then FooLines[0] else '') + ']');
    var TxtEmpty: string:= TT3.Go(Fx, ['query', '--name', 'TEmpty', '--exact', '--db', Db]).StdOut;
    FRec.Add('text: no forward marker on TEmpty', not TRegEx.IsMatch(TxtEmpty, 'forward at line', [roIgnoreCase]));  // dl:ok duplicate-code@fc83 -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
    var RedFoo: TArray<TJSONValue>:= Named(ParseRows(Keep, TT3.Go(Fx, ['query', '--name', 'TFoo', '--exact', '--json', '--db', DbRed]).StdOut), 'qualified_name', 'fwstub.TFoo');
    FRec.Add('red: one fwstub.TFoo row (the stub itself)', Length(RedFoo) = 1, 'rows=' + IntToStr(Length(RedFoo)));
    FRec.Add('red: it is the stub line', (Length(RedFoo) >= 1) and (TT4s1.Str(RedFoo[0], 'start_line') = IntToStr(StubLine)));
    FRec.Add('red: forward_line ABSENT (nothing to fold into)', (Length(RedFoo) >= 1) and NoForward(RedFoo[0], 'forward_line'));
    // ---- CASE B
    var HoJ: TJSONValue:= nil;
    var HoI: TJSONValue:= nil;
    try
      var Hj: string:= TT3.Go(Fx, ['hover', '--qname', 'fwstub.TFoo', '--db', Db, '--format', 'json']).StdOut;
      HoJ:= TJSONObject.ParseJSONValue(Hj.Trim);
      FRec.Add('S4: hover --qname fwstub.TFoo answered JSON', HoJ <> nil, 'got: [' + Copy(Hj, 1, 120) + ']');  // dl:ok large-magic-number@afcb, magic-literal@afcb -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
      FRec.Add('S4: def_line is the REAL declaration, not the stub', (HoJ <> nil) and (TT4s1.Str(HoJ, 'def_line') = IntToStr(RealLine)), 'real=' + IntToStr(RealLine));
      FRec.Add('S4: kind class', (HoJ <> nil) and (TT4s1.Str(HoJ, 'kind') = 'class'));
      HoI:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['hover', '--qname', 'fwstub.IFoo', '--db', Db, '--format', 'json']).StdOut.Trim);
      FRec.Add('S7: hover --qname fwstub.IFoo def_line is the real interface', (HoI <> nil) and (TT4s1.Str(HoI, 'def_line') = IntToStr(IRealLine)));
    finally
      HoI.Free;
      HoJ.Free;
    end;
    var Uri: string:= 'file:///' + Fx.P('src\fwstub.pas').Replace('\', '/');
    var RB: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, Fx.Work, TT4fDb.Guard(Db), [HoverReq(Uri, Fixture, StubLine, 'TFoo', 1),
      HoverReq(Uri, Fixture, RealLine, 'TFoo', 1), HoverReq(Uri, Fixture, ConsumerLine, 'TFoo', 1), HoverReq(Uri, Fixture, OnlyStubLine, 'TOnlyStub', 2)], []);
    try
      var HStub: string:= HoverVal(RB, IdHStub);
      FRec.Add('S4: positional hover on the stub line answers', (HStub <> '') and (HStub <> '<no-reply>'), 'got: [' + HStub + ']');
      FRec.Add('S4: lead line ''forward declaration -> line N''', TRegEx.IsMatch(HStub, '^_forward declaration -> line ' + IntToStr(RealLine) + '_'), 'got: [' + HStub + ']');
      FRec.Add('S4: it describes the real TFoo (its line appears)', TRegEx.IsMatch(HStub, 'line ' + IntToStr(RealLine)), 'got: [' + HStub + ']');
      var HReal: string:= HoverVal(RB, IdHReal);
      FRec.Add('S4 control: hover on the real declaration has NO forward lead line', (HReal <> '') and not TRegEx.IsMatch(HReal, 'forward declaration'), 'got: [' + HReal + ']');
      var HCons: string:= HoverVal(RB, IdHCons);
      FRec.Add('S4: a use of TFoo before its real declaration hovers the real one', TRegEx.IsMatch(HCons, 'line ' + IntToStr(RealLine)) and not TRegEx.IsMatch(HCons, 'line ' + IntToStr(StubLine) + '\b'), 'got: [' + HCons + ']');
      var HOnly: string:= HoverVal(RB, IdHOnly);
      FRec.Add('S2 control: lone TOnlyStub hovers as a class on its own line, no lead line', TRegEx.IsMatch(HOnly, 'TOnlyStub') and not TRegEx.IsMatch(HOnly, 'forward declaration'), 'got: [' + HOnly + ']');
    finally
      RB.Free;
    end;
    // ---- CASE C
    var La: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--quiet']).StdOut;
    var Tmc: TArray<string>:= nil;
    for var L: string in La.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(L, 'too-many-children', [roIgnoreCase]) then
        Tmc:= Tmc + [L];
    FRec.Add('S5 POSITIVE CONTROL: too-many-children fires (11 kids > threshold 10)', Length(Tmc) >= 1, 'rows=' + IntToStr(Length(Tmc)));
    FRec.Add('S5: it fires exactly ONCE (the target measured once)', Length(Tmc) = 1, 'rows=' + IntToStr(Length(Tmc)));
    var Anch: Integer:= -1;
    if Length(Tmc) >= 1 then
    begin
      var M: TMatch:= TRegEx.Match(Tmc[0], '\.pas:(\d+):');
      if M.Success then
        Anch:= StrToInt(M.Groups[1].Value);
    end;
    FRec.Add('S5: anchored on the REAL TFoo, not the stub', (Length(Tmc) >= 1) and (Anch = RealLine), 'anchored=' + IntToStr(Anch) + ' real=' + IntToStr(RealLine));
    // ---- CASE D
    var Oj: TArray<TJSONValue>:= ParseRows(Keep, TT3.Go(Fx, ['outline', '--file', Fx.P('src\fwstub.pas'), '--db', Db, '--format', 'json']).StdOut);
    var OFoo: TArray<TJSONValue>:= Named(Oj, 'qname', 'fwstub.TFoo');
    if (Length(OFoo) = 2) and (StrToIntDef(TT4s1.Str(OFoo[0], 'line'), 0) > StrToIntDef(TT4s1.Str(OFoo[1], 'line'), 0)) then
      OFoo:= [OFoo[1], OFoo[0]];
    FRec.Add('S6: outline keeps BOTH fwstub.TFoo rows', Length(OFoo) = 2, 'rows=' + IntToStr(Length(OFoo)));
    FRec.Add('S6: stub row carries forward_target_line = the real line', (Length(OFoo) = 2) and (TT4s1.Str(OFoo[0], 'line') = IntToStr(StubLine)) and (TT4s1.Str(OFoo[0], 'forward_target_line') = IntToStr(RealLine)));
    FRec.Add('S6: real row has NO forward_target_line', (Length(OFoo) = 2) and (TT4s1.Str(OFoo[1], 'forward_target_line') = ''));
    var OIFoo: TArray<TJSONValue>:= Named(Oj, 'qname', 'fwstub.IFoo');
    if (Length(OIFoo) = 2) and (StrToIntDef(TT4s1.Str(OIFoo[0], 'line'), 0) > StrToIntDef(TT4s1.Str(OIFoo[1], 'line'), 0)) then
      OIFoo:= [OIFoo[1], OIFoo[0]];
    FRec.Add('S6/S7: interface stub row tagged too', (Length(OIFoo) = 2) and (TT4s1.Str(OIFoo[0], 'forward_target_line') = IntToStr(IRealLine)));
    var OOnly: TArray<TJSONValue>:= Named(Oj, 'qname', 'fwstub.TOnlyStub');
    FRec.Add('S2 control: lone stub listed once, untagged', (Length(OOnly) = 1) and (TT4s1.Str(OOnly[0], 'forward_target_line') = ''));
    var OEmpty: TArray<TJSONValue>:= Named(Oj, 'qname', 'fwstub.TEmpty');
    FRec.Add('S3 control: empty class listed once, untagged', (Length(OEmpty) = 1) and (TT4s1.Str(OEmpty[0], 'forward_target_line') = ''));
    var Ot: string:= TT3.Go(Fx, ['outline', '--file', Fx.P('src\fwstub.pas'), '--db', Db]).StdOut;
    var OtFoo: TArray<string>:= nil;
    for var L: string in Ot.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(L, '\s+fwstub\.TFoo\s', [roIgnoreCase]) then
        OtFoo:= OtFoo + [L];
    FRec.Add('S6 text: two TFoo rows', Length(OtFoo) = 2, 'rows=' + IntToStr(Length(OtFoo)));
    var Tagged: Integer:= 0;
    var Untagged: Integer:= 0;
    for var L: string in OtFoo do
    begin
      if TRegEx.IsMatch(L, '^\S+\s+fwstub\.TFoo\s+' + IntToStr(StubLine) + '\s+\[forward -> line ' + IntToStr(RealLine) + '\]\s*$', [roIgnoreCase]) then
        Inc(Tagged);
      if TRegEx.IsMatch(L, '\s' + IntToStr(RealLine) + '\s*$') then
        Inc(Untagged);
    end;
    FRec.Add('S6 text: the stub row ends with ''[forward -> line N]''', Tagged = 1, 'got: [' + string.Join(' | ', OtFoo) + ']');
    FRec.Add('S6 text: the real row is untagged', Untagged = 1, 'got: [' + string.Join(' | ', OtFoo) + ']');
    // ---- CASE E
    Fx.Put('probe\fwprobe.pas', Probe);
    Fx.Put('probe\fwstub.pas', Fixture);
    var DbE: string:= Fx.P('fwprobe.sqlite');
    TT4s1.Idx(Fx, Fx.P('probe'), DbE);
    FRec.Add('probe index built (owns the probe)', TFile.Exists(DbE));
    var PL: TArray<string>:= Probe.Split([#10]);
    var FooLine0: Integer:= -1;
    var OnlyLine0: Integer:= -1;
    for var I: Integer:= 0 to High(PL) do
    begin
      if PL[I] = '  X:= TFo' then FooLine0:= I;
      if PL[I] = '  X:= TOnly' then OnlyLine0:= I;
    end;
    FRec.Add('probe anchors located', (FooLine0 >= 0) and (OnlyLine0 >= 0), 'foo=' + IntToStr(FooLine0) + ' only=' + IntToStr(OnlyLine0));
    var PUri: string:= 'file:///' + Fx.P('probe\fwprobe.pas').Replace('\', '/');
    var RE: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, Fx.Work, TT4fDb.Guard(DbE),
      [TT4fLspReq.Req('textDocument/completion', TT4fRpc.PosParams(PUri, Max(FooLine0, 0), Length(PL[Max(FooLine0, 0)]))),
       TT4fLspReq.Req('textDocument/completion', TT4fRpc.PosParams(PUri, Max(OnlyLine0, 0), Length(PL[Max(OnlyLine0, 0)])))], []);
    try
      var Lab: TArray<string>:= Labels(RE, IdCFoo);
      FRec.Add('completion answered', (Length(Lab) >= 1) and (Lab[0] <> '<no-reply>'), 'labels=[' + string.Join(',', Lab) + ']');
      FRec.Add('S1 completion: exactly ONE TFoo item for prefix TFo (stub folded)', CountOf(Lab, 'TFoo') = 1, 'TFoo items=' + IntToStr(CountOf(Lab, 'TFoo')));
      var LabOnly: TArray<string>:= Labels(RE, IdCOnly);
      FRec.Add('S2 control: exactly ONE TOnlyStub item for prefix TOnly', CountOf(LabOnly, 'TOnlyStub') = 1, 'TOnlyStub items=' + IntToStr(CountOf(LabOnly, 'TOnlyStub')));
    finally
      RE.Free;
    end;
  finally
    Keep.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs1ForwardStubIsNotAClassTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1ForwardStubIsNotAClassTest.T1ForwardStubCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ForwardStubCheck', ['fixture anchors located', 'both indexes built', 'S1: exactly ONE fwstub.TFoo row', 'S1: the row is the REAL declaration',
    'S1: forward_line = the stub''s line', 'S1: heritage survives (it is the real row)', 'S7: exactly ONE fwstub.IFoo row', 'S7: kind interface, the real row',
    'S7: forward_line = the interface stub''s line', 'S2 POSITIVE CONTROL: lone TOnlyStub returned once, as a class', 'S2: no forward_line on a lone stub',
    'S3 POSITIVE CONTROL: TEmpty returned once, as a class', 'S3: no forward_line on an empty class', 'S1 via --qname: one row, the real one, forward_line set',
    'text: one fwstub.TFoo row', 'text: row ends with ''forward at line N place=project''', 'text: no forward marker on TEmpty',
    'red: one fwstub.TFoo row (the stub itself)', 'red: it is the stub line', 'red: forward_line ABSENT (nothing to fold into)',
    'S4: hover --qname fwstub.TFoo answered JSON', 'S4: def_line is the REAL declaration, not the stub', 'S4: kind class',
    'S7: hover --qname fwstub.IFoo def_line is the real interface', 'S4: positional hover on the stub line answers', 'S4: lead line ''forward declaration -> line N''',
    'S4: it describes the real TFoo (its line appears)', 'S4 control: hover on the real declaration has NO forward lead line',
    'S4: a use of TFoo before its real declaration hovers the real one', 'S2 control: lone TOnlyStub hovers as a class on its own line, no lead line',
    'S5 POSITIVE CONTROL: too-many-children fires (11 kids > threshold 10)', 'S5: it fires exactly ONCE (the target measured once)',
    'S5: anchored on the REAL TFoo, not the stub', 'S6: outline keeps BOTH fwstub.TFoo rows', 'S6: stub row carries forward_target_line = the real line',
    'S6: real row has NO forward_target_line', 'S6/S7: interface stub row tagged too', 'S2 control: lone stub listed once, untagged',
    'S3 control: empty class listed once, untagged', 'S6 text: two TFoo rows', 'S6 text: the stub row ends with ''[forward -> line N]''',
    'S6 text: the real row is untagged', 'probe index built (owns the probe)', 'probe anchors located', 'completion answered',
    'S1 completion: exactly ONE TFoo item for prefix TFo (stub folded)', 'S2 control: exactly ONE TOnlyStub item for prefix TOnly']);
  TDUnitX.RegisterTestFixture(TDLT4fs1ForwardStubIsNotAClassTest);

end.
