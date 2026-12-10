unit DLT.T5as5.CallerLine;

/// <summary>Twin of tests\autodoc\run_doc_p3_callerline.ps1: the reference line's label is kind-selected ("Used by:" for a record,
/// "Called from:" for a routine), a uniform list carries no " ?" marker, a mixed list marks only the unverified entry and renders
/// the certain one first; preconditions are read back from the index (dump-call-edges, ambiguous-calls, query --json).</summary>
/// <remarks>35 checks -> 35 tests (one per Check line; the four "B MARKER / B ORDER" checks the runner only reaches when the
/// mixed list has two entries are recorded as failed "not reached" otherwise). Every engine call is a spawned lane engine.
/// Not blocked: the scan's "python" is the comment "no python". Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_doc_p3_callerline.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5CallerLineTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both scenarios once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure CallerLineCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.RegularExpressions,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T5as5.Common;

const
  EDGE_FIELDS = 3;
  TP_ENTRIES = 3;
  MIXED_ENTRIES = 2;
  ASCII_MAX = 126;

type
  TEdge = record
    Width: Integer;
    QName: string;
    Confidence: string;
  end;

  TEntry = record
    Name: string;
    Marked: Boolean;
  end;

function ParseEdges(const pRaw: string): TArray<TEdge>;
begin
  Result:= [];
  for var L: string in pRaw.Split([#10]) do
  begin
    var T: string:= L.Trim;
    if (T = '') or not T.Contains('|') then
      Continue;
    var F: TArray<string>:= T.Split(['|']);
    var E: TEdge;
    E.Width:= Length(F);
    E.QName:= (if Length(F) > 1 then F[1] else '');
    E.Confidence:= (if Length(F) > 2 then F[2] else '');
    Result:= Result + [E];
  end;
end;

function LayoutOk(const pE: TArray<TEdge>): Boolean;
begin
  Result:= Length(pE) > 0;
  for var E: TEdge in pE do
    if E.Width <> EDGE_FIELDS then
      Result:= False;
end;

function EdgesInto(const pE: TArray<TEdge>; const pQName, pConf: string): Integer;
begin
  Result:= 0;
  for var E: TEdge in pE do
    if SameText(E.QName, pQName) and ((pConf = '') or SameText(E.Confidence, pConf)) then
      Inc(Result);
end;

function SplitEntries(const pLine: string): TArray<TEntry>;
begin
  Result:= [];
  var Body: string:= TRegEx.Replace(pLine, '\s*\(\+\d+ more\)\s*$', '', [roIgnoreCase]);
  Body:= TRegEx.Replace(Body, '^.*?(Called from:|Used by:)\s*', '', [roIgnoreCase]);
  for var M: TMatch in TRegEx.Matches(Body, '([^,()]+)\(([^()]*)\)(\s\?)?') do
  begin
    var E: TEntry;
    E.Name:= M.Groups[1].Value.Trim;
    E.Marked:= (M.Groups.Count > 3) and M.Groups[3].Success;  // dl:ok magic-literal@6b35 -- REVIEWED 2026-12-07 DTEST5A: literal copied from the runner check (byte offsets, counts, protocol values) so the twin reads 1:1 with its runner
    Result:= Result + [E];
  end;
end;

function MarkedCount(const pE: TArray<TEntry>): Integer;
begin
  Result:= 0;
  for var E: TEntry in pE do
    if E.Marked then
      Inc(Result);
end;

function DocBlockAtLine(const pLines: TArray<string>; pDecl: Integer): string;
begin
  Result:= '';
  var I: Integer:= pDecl - 2;
  if (I < 0) or (I > High(pLines)) then
    Exit;
  if pLines[I].Trim = '' then
    Dec(I);
  while (I >= 0) and TRegEx.IsMatch(pLines[I], '^\s*///') do
  begin
    Result:= pLines[I].Trim + (if Result = '' then '' else #10 + Result);
    Dec(I);
  end;
end;

function DeclLine(const pDb, pName, pCwd: string): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(T5S5.Eng(['query', '--name', pName, '--db', pDb, '--json'], pCwd).StdOut.Trim);
  if V = nil then
    Exit;
  try
    var Items: TArray<TJSONValue>:= [];
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
        Items:= Items + [E]
    else
      Items:= [V];
    for var E: TJSONValue in Items do
      if SameText(E.GetValue<string>('section', ''), 'interface') then
        Exit(E.GetValue<Integer>('start_line', 0));
  finally
    V.Free;
  end;
end;

function Md5(const pPath: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pPath);
end;

function Has(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

function OneLine(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10).Replace(#10, ' / ');
end;

procedure ScenarioA(pRec: TC4Rec; const pWork, pCwd: string);
begin
  var Sa: string:= TPath.Combine(pWork, 'a');
  TDirectory.CreateDirectory(Sa);
  var Tgt: string:= TPath.Combine(Sa, 'callerline.pas');
  var Db: string:= TPath.Combine(Sa, 'a.sqlite');
  TFile.Copy(TDLPaths.Repo('tests\autodoc\fixtures\docp3\callerline.pas'), Tgt);
  T5S5.Eng(['index', Sa, '--db', Db], pCwd);
  var Raw: string:= T5S5.Eng(['dump-call-edges', '--db', Db], pCwd).StdOut.Replace(#13#10, #10);
  var Ed: TArray<TEdge>:= ParseEdges(Raw);
  pRec.Add('A FORMAT: dump-call-edges still emits exactly ref_id|target_qname|confidence (3 fields)', LayoutOk(Ed), 'raw=' + OneLine(Raw));
  for var Nm: string in ['MakePoint', 'SumPoint'] do
    pRec.Add('A PRECONDITION: the index holds exactly ONE certain call edge into ' + Nm, EdgesInto(Ed, 'callerline.' + Nm, 'certain') = 1, 'edges=' + OneLine(Raw));
  var Amb: string:= T5S5.Eng(['ambiguous-calls', '--db', Db], pCwd).StdOut.Replace(#13#10, #10);
  pRec.Add('A PRECONDITION: A''s index holds NO unresolved call site (the control lists are uniformly CERTAIN, not merely unmarked)',
    Has(Amb, '(?m)^0 ambiguous call\(s\)') and not Has(Amb, '\[unverified\]'), OneLine(Amb));
  pRec.Add('A PRECONDITION: the index holds NO call edge into TPoint2 (its list is uniformly UNCERTAIN, not merely unmarked)',
    EdgesInto(Ed, 'callerline.TPoint2', '') = 0, 'edges=' + OneLine(Raw));
  T5S5.Eng(['document', '--unit', Tgt, '--db', Db, '--apply'], pCwd);
  var Md5a: string:= Md5(Tgt);
  T5S5.Eng(['index', Sa, '--db', Db], pCwd);
  var Text: string:= TFile.ReadAllText(Tgt);
  var Lines: TArray<string>:= TFile.ReadAllLines(Tgt);
  var Blk: array[0..2] of string;
  var Names: TArray<string>:= ['TPoint2', 'MakePoint', 'SumPoint'];
  for var I: Integer:= 0 to 2 do
  begin
    var Ln: Integer:= DeclLine(Db, Names[I], pCwd);
    pRec.Add('A: ' + Names[I] + ' resolved to an interface declaration line', Ln > 0, 'line=' + IntToStr(Ln));
    Blk[I]:= DocBlockAtLine(Lines, Ln);
  end;
  var UsedBy: TArray<string>:= [];
  var CalledFrom: Integer:= 0;
  for var L: string in Lines do
    if Has(L, '^\s*///') then
    begin
      if Has(L, 'Used by:') then
        UsedBy:= UsedBy + [L];
      if Has(L, 'Called from:') then
        Inc(CalledFrom);
    end;
  pRec.Add('A CONTROL: exactly ONE "Used by:" line in the applied file', Length(UsedBy) = 1, 'count=' + IntToStr(Length(UsedBy)));
  pRec.Add('A CONTROL: exactly TWO "Called from:" lines in the applied file', CalledFrom = 2, 'count=' + IntToStr(CalledFrom));
  pRec.Add('A LABEL: TPoint2 (a RECORD) renders "Used by:"', Has(Blk[0], 'Used by:'), OneLine(Blk[0]));
  pRec.Add('A LABEL: TPoint2 does NOT render "Called from:"', not Has(Blk[0], 'Called from:'), OneLine(Blk[0]));
  for var I: Integer:= 1 to 2 do
  begin
    pRec.Add('A LABEL: ' + Names[I] + ' (a FUNCTION) renders "Called from:"', Has(Blk[I], 'Called from:'), OneLine(Blk[I]));
    pRec.Add('A LABEL: ' + Names[I] + ' does NOT render "Used by:"', not Has(Blk[I], 'Used by:'), OneLine(Blk[I]));
  end;
  var Markers: Integer:= TRegEx.Matches(Text, '\)\s\?').Count;
  pRec.Add('A MARKER: the whole applied file carries ZERO " ?" markers', Markers = 0, 'markers=' + IntToStr(Markers));
  if Length(UsedBy) = 1 then
  begin
    var Tp: TArray<TEntry>:= SplitEntries(UsedBy[0]);
    pRec.Add('A MARKER: TPoint2 uniformly-UNCERTAIN list has 3 entries and no marker', (Length(Tp) = TP_ENTRIES) and (MarkedCount(Tp) = 0), UsedBy[0].Trim);
  end
  else
    pRec.Add('A MARKER: TPoint2 uniformly-UNCERTAIN list has 3 entries and no marker', False, 'no single "Used by:" line to inspect');
  for var I: Integer:= 1 to 2 do
  begin
    var L: string:= '';
    for var S: string in Blk[I].Split([#10]) do
      if (L = '') and Has(S, 'Called from:') then
        L:= S;
    var E: TArray<TEntry>:= SplitEntries(L);
    pRec.Add('A MARKER: ' + Names[I] + '''s uniformly-CERTAIN list still renders plain (unchanged)', (Length(E) = 1) and not E[0].Marked, L.Trim);
    pRec.Add('A MARKER: ' + Names[I] + '''s single entry is the callerline.OriginSum edge the PRECONDITION asserted certain',
      (Length(E) = 1) and SameText(E[0].Name, 'callerline.OriginSum'), L.Trim);
  end;
  T5S5.Eng(['document', '--unit', Tgt, '--db', Db, '--apply', '--json'], pCwd);
  var Md5b: string:= Md5(Tgt);
  pRec.Add('A IDEMPOTENT: a second --apply after a reindex is byte-identical', SameText(Md5a, Md5b), 'c1=' + Md5a + ' c2=' + Md5b);
  var Bad: string:= '';
  for var L: string in Lines do
    if Has(L, '^\s*///') then
      for var Ch: Char in L do
        if Ord(Ch) > ASCII_MAX then
        begin
          Bad:= Bad + L + ' | ';
          Break;
        end;
  pRec.Add('A: every emitted /// line is 7-bit ASCII', Bad = '', Bad);
end;

procedure ScenarioB(pRec: TC4Rec; const pWork, pCwd: string);
begin
  var Sb: string:= TPath.Combine(pWork, 'b');
  TDirectory.CreateDirectory(Sb);
  TFile.Copy(TDLPaths.Repo('tests\autodoc\fixtures\docp3\callerline_mixed.pas'), TPath.Combine(Sb, 'callerline_mixed.pas'));
  TFile.Copy(TDLPaths.Repo('tests\autodoc\fixtures\docp3\callerline_mixedcross.pas'), TPath.Combine(Sb, 'callerline_mixedcross.pas'));
  var Db: string:= TPath.Combine(Sb, 'b.sqlite');
  T5S5.Eng(['index', Sb, '--db', Db], pCwd);
  var Raw: string:= T5S5.Eng(['dump-call-edges', '--db', Db], pCwd).StdOut.Replace(#13#10, #10);
  var Ed: TArray<TEdge>:= ParseEdges(Raw);
  pRec.Add('B FORMAT: dump-call-edges still emits exactly ref_id|target_qname|confidence (3 fields)', LayoutOk(Ed), 'raw=' + OneLine(Raw));
  pRec.Add('B PRECONDITION: the index holds exactly ONE certain call edge into Ping', EdgesInto(Ed, 'callerline_mixed.Ping', 'certain') = 1, 'edges=' + OneLine(Raw));
  var Amb: string:= T5S5.Eng(['ambiguous-calls', '--db', Db], pCwd).StdOut.Replace(#13#10, #10);
  pRec.Add('B PRECONDITION: the cross-unit site FarCaller is UNRESOLVED in the index',
    Has(Amb, 'callerline_mixedcross\.FarCaller\s+\(callerline_mixedcross\.pas\)\s+\[unverified\]'), OneLine(Amb));
  pRec.Add('B PRECONDITION: NearCaller is NOT in the unresolved set (so the two halves really differ)', not Has(Amb, 'callerline_mixed\.NearCaller'), OneLine(Amb));
  var OutB: string:= T5S5.Eng(['document', '--qname', 'callerline_mixed.Ping', '--db', Db], pCwd).StdOut;
  var LineB: string:= '';
  for var S: string in OutB.Replace(#13#10, #10).Split([#10]) do
    if (LineB = '') and Has(S, '(Called from:|Used by:)') then
      LineB:= S;
  pRec.Add('B: a reference line was rendered for Ping', LineB <> '', OutB);
  pRec.Add('B LABEL: Ping (a PROCEDURE) renders "Called from:"', Has(LineB, 'Called from:'), LineB);
  var E: TArray<TEntry>:= SplitEntries(LineB);
  pRec.Add('B: the mixed list renders exactly TWO entries', Length(E) = MIXED_ENTRIES, Format('entries=%d :: %s', [Length(E), LineB.Trim]));
  if Length(E) <> MIXED_ENTRIES then
  begin
    for var Id: string in ['B MARKER: exactly ONE of the two entries carries " ?"', 'B MARKER: the UNVERIFIED entry (FarCaller) carries " ?"',
      'B MARKER: the CERTAIN entry (NearCaller) does NOT carry " ?"', 'B ORDER: the certain entry is rendered FIRST (ordering unchanged)'] do
      pRec.Add(Id, False, 'not reached: the runner checks this only on a two-entry list');
    Exit;
  end;
  pRec.Add('B MARKER: exactly ONE of the two entries carries " ?"', MarkedCount(E) = 1, LineB.Trim);
  var NearIx: Integer:= -1;
  var FarIx: Integer:= -1;
  for var I: Integer:= 0 to High(E) do
  begin
    if Has(E[I].Name, 'NearCaller') then
      NearIx:= I;
    if Has(E[I].Name, 'FarCaller') then
      FarIx:= I;
  end;
  pRec.Add('B MARKER: the UNVERIFIED entry (FarCaller) carries " ?"', (FarIx >= 0) and E[FarIx].Marked, LineB.Trim);
  pRec.Add('B MARKER: the CERTAIN entry (NearCaller) does NOT carry " ?"', (NearIx >= 0) and not E[NearIx].Marked, LineB.Trim);
  pRec.Add('B ORDER: the certain entry is rendered FIRST (ordering unchanged)', Has(E[0].Name, 'NearCaller'), LineB.Trim);
end;

procedure TDLT5as5CallerLineTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5as5callerline');
  try
    var Cwd: string:= TPath.Combine(Work, 'cwd');
    TDirectory.CreateDirectory(Cwd);
    ScenarioA(FRec, Work, Cwd);
    ScenarioB(FRec, Work, Cwd);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT5as5CallerLineTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5CallerLineTest.CallerLineCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('CallerLineCheck', [
    'A FORMAT: dump-call-edges still emits exactly ref_id|target_qname|confidence (3 fields)',
    'A PRECONDITION: the index holds exactly ONE certain call edge into MakePoint',
    'A PRECONDITION: the index holds exactly ONE certain call edge into SumPoint',
    'A PRECONDITION: A''s index holds NO unresolved call site (the control lists are uniformly CERTAIN, not merely unmarked)',
    'A PRECONDITION: the index holds NO call edge into TPoint2 (its list is uniformly UNCERTAIN, not merely unmarked)',
    'A: TPoint2 resolved to an interface declaration line', 'A: MakePoint resolved to an interface declaration line',
    'A: SumPoint resolved to an interface declaration line',
    'A CONTROL: exactly ONE "Used by:" line in the applied file', 'A CONTROL: exactly TWO "Called from:" lines in the applied file',
    'A LABEL: TPoint2 (a RECORD) renders "Used by:"', 'A LABEL: TPoint2 does NOT render "Called from:"',
    'A LABEL: MakePoint (a FUNCTION) renders "Called from:"', 'A LABEL: MakePoint does NOT render "Used by:"',
    'A LABEL: SumPoint (a FUNCTION) renders "Called from:"', 'A LABEL: SumPoint does NOT render "Used by:"',
    'A MARKER: the whole applied file carries ZERO " ?" markers',
    'A MARKER: TPoint2 uniformly-UNCERTAIN list has 3 entries and no marker',
    'A MARKER: MakePoint''s uniformly-CERTAIN list still renders plain (unchanged)',
    'A MARKER: MakePoint''s single entry is the callerline.OriginSum edge the PRECONDITION asserted certain',
    'A MARKER: SumPoint''s uniformly-CERTAIN list still renders plain (unchanged)',
    'A MARKER: SumPoint''s single entry is the callerline.OriginSum edge the PRECONDITION asserted certain',
    'A IDEMPOTENT: a second --apply after a reindex is byte-identical', 'A: every emitted /// line is 7-bit ASCII',
    'B FORMAT: dump-call-edges still emits exactly ref_id|target_qname|confidence (3 fields)',
    'B PRECONDITION: the index holds exactly ONE certain call edge into Ping',
    'B PRECONDITION: the cross-unit site FarCaller is UNRESOLVED in the index',
    'B PRECONDITION: NearCaller is NOT in the unresolved set (so the two halves really differ)',
    'B: a reference line was rendered for Ping', 'B LABEL: Ping (a PROCEDURE) renders "Called from:"',
    'B: the mixed list renders exactly TWO entries',
    'B MARKER: exactly ONE of the two entries carries " ?"', 'B MARKER: the UNVERIFIED entry (FarCaller) carries " ?"',
    'B MARKER: the CERTAIN entry (NearCaller) does NOT carry " ?"', 'B ORDER: the certain entry is rendered FIRST (ordering unchanged)']);
  TDUnitX.RegisterTestFixture(TDLT5as5CallerLineTest);

end.
