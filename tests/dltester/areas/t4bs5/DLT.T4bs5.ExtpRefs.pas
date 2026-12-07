unit DLT.T4bs5.ExtpRefs;

/// <summary>Twin of run_v152_EXTP_refs.ps1 (1.52 EXTP): the refs and symbols the parser owes -- W write-through refs on the root and intermediates of a written member chain (not on Self, none for a read chain, the root bound to the field, `usages --name` counts the write under writes), A anonymous-method parameters are param symbols and unused-parameter ignores them, E the exception-handler variable is a write bound to the handler variable and write-only-local ignores it, C class constructor / destructor bodies go to the class routines and their locals to their own routine, I1 a subscripted receiver binds through the element type, P1 no parse error.</summary>
/// <remarks>Same 20 checks as the runner. Fixtures: tests\autotest\fixtures\v152-EXTP (copied, indexed with --library-db none). Rows come from `sql --json --limit 0` (positional, mapped onto column names). The runner's PENDING-HANDOVER branches fail in the runner as well (W1b, W5), so they are plain checks here. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_EXTP_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5ExtpRefsTest = class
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
    procedure T1ExtpRefsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs4.Common,
  DLT.T4bs5.Common;

const
  FxRel = 'tests\autotest\fixtures\v152-EXTP';
  RefSql = 'select f.path path, r.id id, r.start_line line, r.start_col col, r.kind kind, r.name_text name, s.qualified_name target, r.receiver_text rcv, ' +
    'r.receiver_type_text rcvtype, (select mode from member_accesses m where m.ref_id = r.id) mode ' +
    'from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.symbol_id';
  SymSql = 'select s.id id, s.kind kind, s.name name, s.qualified_name qname, p.qualified_name parent, s.start_line line, s.start_col col ' +
    'from symbols s left join symbols p on p.id = s.parent_id';
  HolderSql = 'select s.id id, s.kind kind, s.is_class_method cm, s.impl_start_line impl, s.name name, s.parent_id parent from symbols s where s.qualified_name in ' +
    '(''uPDefs.TPHolder.Create'', ''uPDefs.TPHolder.Destroy'', ''uPDefs.TPHolder.Create.lClassSeed'', ''uPDefs.TPHolder.Create.lInstSeed'', ''uPProbe.TPProbe.WriteChain'')';
  Probe = 'uPProbe.pas';

type
  /// <summary>Row indices of one query result with accessors.</summary>
  TRows = TTwinRows;

/// <summary>Text of a fixture file of the repo.</summary>
/// <param name="pName">File name.</param>
/// <returns>The text.</returns>
function FxText(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TT4s.Repo(FxRel + '\' + pName));
end;

/// <summary>1-based line holding a text (case-insensitive substring, first hit).</summary>
/// <param name="pFile">Fixture file name.</param>
/// <param name="pText">The text.</param>
/// <returns>The line number; raises when the fixture lost the line.</returns>
function GetLine(const pFile, pText: string): Integer;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Text:= FxText(pFile);
    for var I: Integer:= 0 to L.Count - 1 do
      if L[I].ToLower.Contains(pText.ToLower) then
        Exit(I + 1);
  finally
    L.Free;
  end;
  raise EArgumentException.Create('fixture ' + pFile + ' lost the line ' + pText);
end;

/// <summary>1-based column of a whole-word token on the first line holding a text.</summary>
/// <param name="pFile">Fixture file name.</param>
/// <param name="pText">Line text.</param>
/// <param name="pToken">The token.</param>
/// <returns>The column.</returns>
function GetCol(const pFile, pText, pToken: string): Integer;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Text:= FxText(pFile);
    for var I: Integer:= 0 to L.Count - 1 do
      if L[I].ToLower.Contains(pText.ToLower) then
      begin
        var M: TMatch:= TRegEx.Match(L[I], '\b' + TRegEx.Escape(pToken) + '\b');
        if M.Success then
          Exit(M.Index);  // TMatch.Index is 1-based
      end;
  finally
    L.Free;
  end;
  raise EArgumentException.Create('line ' + pText + ' has no token ' + pToken);
end;

/// <summary>Row indices of the probe refs on one line with a name (and optionally a kind).</summary>
/// <param name="pAll">All refs.</param>
/// <param name="pLineText">Text of the probe line.</param>
/// <param name="pName">The ref name.</param>
/// <param name="pKind">Kind or '' for any.</param>
/// <returns>The matching row indices.</returns>
function Refs(const pAll: TRows; const pLineText, pName: string; const pKind: string = ''): TArray<Integer>;
begin
  Result:= nil;
  var Ln: string:= IntToStr(GetLine(Probe, pLineText));
  for var I: Integer:= 0 to pAll.Count - 1 do
    if TRegEx.IsMatch(pAll.Cell(I, 'path'), '\\' + TRegEx.Escape(Probe) + '$', [roIgnoreCase]) and (pAll.Cell(I, 'line') = Ln) and SameText(pAll.Cell(I, 'name'), pName) and
      ((pKind = '') or (pAll.Cell(I, 'kind') = pKind)) then
      Result:= Result + [I];
end;

/// <summary>Compact text of matched rows.</summary>
/// <param name="pAll">The rows.</param>
/// <param name="pIdx">Row indices.</param>
/// <returns>kind@line:col-&gt;target joined by ' | '.</returns>
function Show(const pAll: TRows; const pIdx: TArray<Integer>): string;
begin
  Result:= '';
  for var I: Integer in pIdx do
    Result:= Result + (if Result = '' then '' else ' | ') + pAll.Cell(I, 'kind') + '@' + pAll.Cell(I, 'line') + ':' + pAll.Cell(I, 'col') + '->' + pAll.Cell(I, 'target');
end;

/// <summary>Row indices of a symbol query by qualified name.</summary>
/// <param name="pSyms">Symbol rows.</param>
/// <param name="pQName">Qualified name.</param>
/// <param name="pKind">Kind or '' for any.</param>
/// <returns>The matching rows.</returns>
function SymBy(const pSyms: TRows; const pQName: string; const pKind: string = ''): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to pSyms.Count - 1 do
    if (pSyms.Cell(I, 'qname') = pQName) and ((pKind = '') or (pSyms.Cell(I, 'kind') = pKind)) then
      Result:= Result + [I];
end;

/// <summary>Count of findings whose message matches a pattern (case-insensitive).</summary>
/// <param name="pAll">The findings.</param>
/// <param name="pPattern">The pattern.</param>
/// <returns>The count.</returns>
function MsgCount(const pAll: TArray<TS4Find>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var F: TS4Find in pAll do
    if TT4s.Rx(F.Msg, pPattern) then
      Inc(Result);
end;

/// <summary>All messages of findings joined for a failure detail.</summary>
/// <param name="pAll">The findings.</param>
/// <returns>The messages.</returns>
function Msgs(const pAll: TArray<TS4Find>): string;
begin
  Result:= '';
  for var F: TS4Find in pAll do
    Result:= Result + (if Result = '' then '' else ' | ') + F.Msg;
end;

procedure TDLT4bs5ExtpRefsTest.SetupFixture;  // dl:ok cyclomatic-complexity@cf33 -- REVIEWED 2026-12-06 DTEST4B: the whole runner script is replayed once in SetupFixture, a split would hide the runner order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5extp');
  try
    TT4s.CopyTop(Fx, FxRel, 'fx');
    var Db: string:= Fx.P('fx.sqlite');
    var Log: string:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db, '--library-db', 'none']).Both;
    var All: TRows:= TT5.SqlAll(Fx, Db, RefSql);
    var Syms: TRows:= TT5.SqlAll(Fx, Db, SymSql);
    // W: writes through a member chain
    var WLine: string:= 'edtF1.DataBinding.DataField := pName;';
    var W1Root: TArray<Integer>:= Refs(All, WLine, 'edtF1', 'write-through');
    var W1Mid: TArray<Integer>:= Refs(All, WLine, 'DataBinding', 'write-through');
    var W1Leaf: TArray<Integer>:= Refs(All, WLine, 'DataField', 'write-through');
    var W1Read: TArray<Integer>:= Refs(All, WLine, 'edtF1', 'read');
    var W1Member: TArray<Integer>:= Refs(All, WLine, 'DataField', 'member-access');
    FRec.Add('W1 root and intermediate of a written member chain carry one write-through each', (Length(W1Root) = 1) and (Length(W1Mid) = 1) and (Length(W1Leaf) = 0),
      Show(All, W1Root) + ' / ' + Show(All, W1Mid) + ' / ' + Show(All, W1Leaf));
    FRec.Add('W1+ control: the read of the root and the member-access of the leaf are kept',
      (Length(W1Read) = 1) and (Length(W1Member) = 1) and (All.Cell(W1Member[0], 'mode') = 'write'), Show(All, W1Read) + ' / ' + Show(All, W1Member));
    FRec.Add('W1b write-through of the root is bound to the field', (Length(W1Root) = 1) and (All.Cell(W1Root[0], 'target') = 'uPProbe.TPProbe.edtF1'), Show(All, W1Root));
    var UText: string:= TT3.Go(Fx, ['usages', '--name', 'edtF1', '--db', Db]).StdOut;
    var UW: TMatch:= TRegEx.Match(UText, 'writes: (\d+)');
    var UC: TMatch:= TRegEx.Match(UText, 'calls: (\d+)');
    var W5: Boolean:= UW.Success and (StrToInt(UW.Groups[1].Value) >= 1) and UC.Success and (StrToInt(UC.Groups[1].Value) = 0);
    FRec.Add('W5 usages --name edtF1 reports the write through the chain', W5, UText);
    var W2Line: string:= 'Self.edtF2.DataBinding.DataField := pName;';
    var W2Root: TArray<Integer>:= Refs(All, W2Line, 'edtF2', 'write-through');
    var W2Mid: TArray<Integer>:= Refs(All, W2Line, 'DataBinding', 'write-through');
    var W2Self: TArray<Integer>:= Refs(All, W2Line, 'Self', 'write-through');
    FRec.Add('W2 a Self-rooted chain marks its members, not Self', (Length(W2Root) = 1) and (Length(W2Mid) = 1) and (Length(W2Self) = 0),
      Show(All, W2Root) + ' / ' + Show(All, W2Mid) + ' / ' + Show(All, W2Self));
    var RLine: string:= 'Result := edtF1.DataBinding.DataField;';
    var W3: Integer:= 0;
    for var N: string in ['edtF1', 'DataBinding'] do
      W3:= W3 + Length(Refs(All, RLine, N, 'write-through'));
    var W3Read: TArray<Integer>:= Refs(All, RLine, 'edtF1', 'read');
    FRec.Add('W3 a read chain carries no write-through (twin: W1)', (W3 = 0) and (Length(W3Read) = 1) and (Length(W1Root) = 1), IntToStr(W3) + ' / read ' + Show(All, W3Read));
    var W4: TArray<Integer>:= Refs(All, 'edtF2 := nil;', 'edtF2', 'write');
    FRec.Add('W4 held: a bare assignment is a write', (Length(W4) = 1) and (All.Cell(W4[0], 'target') = 'uPProbe.TPProbe.edtF2'), Show(All, W4));
    // A: anonymous-method parameters
    var PA: TArray<Integer>:= SymBy(Syms, 'uPProbe.TPProbe.AnonUse.pA');
    var PB: TArray<Integer>:= SymBy(Syms, 'uPProbe.TPProbe.AnonUse.pB');
    var PS: TArray<Integer>:= SymBy(Syms, 'uPProbe.TPProbe.AnonUnused.pSender');
    var RA: TArray<Integer>:= Refs(All, 'Result := pA + Length(pB);', 'pA', 'read');
    var RB: TArray<Integer>:= Refs(All, 'Result := pA + Length(pB);', 'pB', 'read');
    var OkA: Boolean:= (Length(PA) = 1) and (Syms.Cell(PA[0], 'kind') = 'param') and (Syms.Cell(PA[0], 'parent') = 'uPProbe.TPProbe.AnonUse') and (Length(PB) = 1) and (Length(PS) = 1) and  // dl:ok boolean-expression-complexity@87da -- REVIEWED 2026-12-06 DTEST4B: one conjunction per runner Check expression, mirrors the runner line for line
      (Length(RA) = 1) and (All.Cell(RA[0], 'target') = 'uPProbe.TPProbe.AnonUse.pA') and (Length(RB) = 1) and (All.Cell(RB[0], 'target') = 'uPProbe.TPProbe.AnonUse.pB');
    FRec.Add('A1 anonymous-method parameters are param symbols and their reads bind', OkA,
      'syms pA=' + IntToStr(Length(PA)) + ' pB=' + IntToStr(Length(PB)) + ' pSender=' + IntToStr(Length(PS)) + ' / ' + Show(All, RA) + ' / ' + Show(All, RB));
    var PIdx: TArray<Integer>:= SymBy(Syms, 'uPProbe.TPProbe.ReadIndexed.pIdx', 'param');
    var RIdx: TArray<Integer>:= Refs(All, 'Result := FArr[pIdx].Count;', 'pIdx', 'read');
    FRec.Add('A1+ control: a named parameter and its read', (Length(PIdx) = 1) and (Length(RIdx) = 1) and (All.Cell(RIdx[0], 'target') = 'uPProbe.TPProbe.ReadIndexed.pIdx'), Show(All, RIdx));
    var Up: TArray<TS4Find>:= TT4s.LintAll(Fx, Db, 'unused-parameter', True, ['--enable', 'unused-parameter']);
    FRec.Add('A2 unused-parameter ignores an unused anonymous-method parameter', MsgCount(Up, 'pSender') = 0, Msgs(Up));
    FRec.Add('A2+ control: unused-parameter reports the unused named parameter', MsgCount(Up, 'pUnused') = 1, Msgs(Up));
    // E: handler variable
    var ECol: string:= IntToStr(GetCol(Probe, 'on E: EConvertError do', 'E'));
    var E1: TArray<Integer>:= nil;
    for var I: Integer in Refs(All, 'on E: EConvertError do', 'E') do
      if All.Cell(I, 'col') = ECol then
        E1:= E1 + [I];
    FRec.Add('E1 the handler variable token is a write bound to the handler variable',
      (Length(E1) = 1) and (All.Cell(E1[0], 'kind') = 'write') and (All.Cell(E1[0], 'target') = 'uPProbe.TPProbe.TryIt.E'), Show(All, E1));
    var E1R: TArray<Integer>:= Refs(All, 'raise Exception.Create(E.Message);', 'E', 'read');
    FRec.Add('E1+ control: E of E.Message is a read bound to the same symbol', (Length(E1R) = 1) and (All.Cell(E1R[0], 'target') = 'uPProbe.TPProbe.TryIt.E'), Show(All, E1R));  // dl:ok duplicate-code@dfe1 -- REVIEWED 2026-12-06 DTEST4B: twin of a runner whose own blocks repeat (same Refs / Show query shape per arm)
    var Wo: TArray<TS4Find>:= TT4s.LintAll(Fx, Db, 'write-only-local', True, ['--enable', 'write-only-local']);
    FRec.Add('E2 write-only-local ignores an unread handler variable', MsgCount(Wo, '"(e|eunused)"') = 0, Msgs(Wo));
    FRec.Add('E2+ control: write-only-local reports a local assigned and never read', MsgCount(Wo, 'ldead') = 1, Msgs(Wo));
    // C: class constructor / destructor bodies
    var Hs: TRows:= TT5.SqlAll(Fx, Db, HolderSql);
    var HolderSym: TFunc<string, string, TArray<Integer>>:=
      function(pKind, pCm: string): TArray<Integer>
      begin
        Result:= nil;
        for var I: Integer:= 0 to Hs.Count - 1 do
          if (Hs.Cell(I, 'kind') = pKind) and (Hs.Cell(I, 'cm') = pCm) then
            Result:= Result + [I];
      end;
    var CC: TArray<Integer>:= HolderSym('constructor', '1');
    var IC: TArray<Integer>:= HolderSym('constructor', '0');
    var CD: TArray<Integer>:= HolderSym('destructor', '1');
    var ID: TArray<Integer>:= HolderSym('destructor', '0');
    var LnCC: string:= IntToStr(GetLine('uPDefs.pas', 'class constructor TPHolder.Create;'));
    var LnIC: string:= IntToStr(GetLine('uPDefs.pas', 'constructor TPHolder.Create(pA: Integer);'));
    var LnCD: string:= IntToStr(GetLine('uPDefs.pas', 'class destructor TPHolder.Destroy;'));
    var LnID: string:= IntToStr(GetLine('uPDefs.pas', 'destructor TPHolder.Destroy;'));
    if LnID = LnCD then
    begin
      var Ls: TStringList:= TStringList.Create;
      try
        Ls.Text:= FxText('uPDefs.pas');
        for var I: Integer:= 0 to Ls.Count - 1 do
          if TRegEx.IsMatch(Ls[I], '^destructor TPHolder\.Destroy;') then
          begin
            LnID:= IntToStr(I + 1);
            Break;
          end;
      finally
        Ls.Free;
      end;
    end;
    var ShowH: string:= '';
    for var I: Integer:= 0 to Hs.Count - 1 do
      ShowH:= ShowH + (if ShowH = '' then '' else ' | ') + Hs.Cell(I, 'name') + '/' + Hs.Cell(I, 'kind') + '/cm=' + Hs.Cell(I, 'cm') + '/impl=' + Hs.Cell(I, 'impl') + '/id=' + Hs.Cell(I, 'id') +
        '/parent=' + Hs.Cell(I, 'parent');
    var OkC: Boolean:= (Length(CC) = 1) and (Length(IC) = 1) and (Length(CD) = 1) and (Length(ID) = 1) and (Hs.Cell(CC[0], 'impl') = LnCC) and (Hs.Cell(IC[0], 'impl') = LnIC) and  // dl:ok boolean-expression-complexity@9d9f -- REVIEWED 2026-12-06 DTEST4B: one conjunction per runner Check expression, mirrors the runner line for line
      (Hs.Cell(CD[0], 'impl') = LnCD) and (Hs.Cell(ID[0], 'impl') = LnID);
    FRec.Add('C1 a class constructor / destructor body goes to the class routine, not the instance one', OkC, ShowH + ' want cc=' + LnCC + ' ic=' + LnIC + ' cd=' + LnCD + ' id=' + LnID);
    var Lcs: TArray<Integer>:= nil;
    var Lis: TArray<Integer>:= nil;
    var Wc: TArray<Integer>:= nil;
    for var I: Integer:= 0 to Hs.Count - 1 do
      if Hs.Cell(I, 'name') = 'lClassSeed' then
        Lcs:= Lcs + [I]
      else if Hs.Cell(I, 'name') = 'lInstSeed' then
        Lis:= Lis + [I]
      else if Hs.Cell(I, 'name') = 'WriteChain' then
        Wc:= Wc + [I];
    FRec.Add('C2 locals of each body are parented to their own routine',
      (Length(Lcs) = 1) and (Length(Lis) = 1) and (Length(CC) = 1) and (Length(IC) = 1) and (Hs.Cell(Lcs[0], 'parent') = Hs.Cell(CC[0], 'id')) and (Hs.Cell(Lis[0], 'parent') = Hs.Cell(IC[0], 'id')), ShowH);  // dl:ok boolean-expression-complexity@b0d7 -- REVIEWED 2026-12-06 DTEST4B: one conjunction per runner Check expression, mirrors the runner line for line
    FRec.Add('C1+ control: an ordinary method body is matched',
      (Length(Wc) = 1) and (Hs.Cell(Wc[0], 'impl') = IntToStr(GetLine(Probe, 'procedure TPProbe.WriteChain(const pName: string);'))), ShowH);
    // held
    var I1: TArray<Integer>:= Refs(All, 'Result := FArr[pIdx].Count;', 'Count');
    FRec.Add('I1 held: a member of a subscripted receiver binds through the element type',
      (Length(I1) = 1) and (All.Cell(I1[0], 'target') = 'uPDefs.TPItem.Count') and (All.Cell(I1[0], 'rcvtype') = 'TPItem'), Show(All, I1));
    var Diag: Integer:= 0;
    for var Ln: string in Log.Split([#10]) do
      if TT4s.Rx(Ln, 'parse error|parse-errors=[1-9]') then
        Inc(Diag);
    FRec.Add('P1 no parse error in any fixture', Diag = 0, Log);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5ExtpRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5ExtpRefsTest.T1ExtpRefsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExtpRefsCheck', ['W1 root and intermediate of a written member chain carry one write-through each',
    'W1+ control: the read of the root and the member-access of the leaf are kept', 'W1b write-through of the root is bound to the field',
    'W5 usages --name edtF1 reports the write through the chain', 'W2 a Self-rooted chain marks its members, not Self',
    'W3 a read chain carries no write-through (twin: W1)', 'W4 held: a bare assignment is a write',
    'A1 anonymous-method parameters are param symbols and their reads bind', 'A1+ control: a named parameter and its read',
    'A2 unused-parameter ignores an unused anonymous-method parameter', 'A2+ control: unused-parameter reports the unused named parameter',
    'E1 the handler variable token is a write bound to the handler variable', 'E1+ control: E of E.Message is a read bound to the same symbol',
    'E2 write-only-local ignores an unread handler variable', 'E2+ control: write-only-local reports a local assigned and never read',
    'C1 a class constructor / destructor body goes to the class routine, not the instance one', 'C2 locals of each body are parented to their own routine',
    'C1+ control: an ordinary method body is matched', 'I1 held: a member of a subscripted receiver binds through the element type',
    'P1 no parse error in any fixture']);
  TDUnitX.RegisterTestFixture(TDLT4bs5ExtpRefsTest);

end.
