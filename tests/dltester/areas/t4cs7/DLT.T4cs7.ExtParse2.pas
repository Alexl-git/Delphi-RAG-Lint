unit DLT.T4cs7.ExtParse2;

/// <summary>Twin of run_v168_EXT_PARSE2.ps1 (EXT168-PARSE2): routine-local inline record fields hang under their local (uLocRec.UseIt.vLoc.LA) and bind; a cast to a routine-local type (PLocBytes(@AValue)^) is a cast, not an unbound call (no call edge), and the purity stage scores no unbound call for it. P = controls, X = the contract (RED on the base).</summary>
/// <remarks>38 runner checks -> 38 tests, 1:1. Spawned engine: index of the copied fixture tests\fixtures\v168\parse2, then `sql --json`. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT_PARSE2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7ExtParse2Test = class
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
    procedure T4cs7ExtParse2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T4cs7.Common;

const
  ID_IX = 'index built';
  ID_INS1 = 'instrument: symbols read back (>= 30)';
  ID_INS2 = 'instrument: refs read back (>= 40)';
  ID_P1 = 'P1 named local record type: vN.NA bound to uLocRec.UseIt.TNamedLoc.NA';
  ID_P2 = 'P2 vLoc itself is local_var uLocRec.UseIt.vLoc, parent the routine';
  ID_P3 = 'P3 a plain local (vInt: Integer) has no child symbols';
  ID_P4 = 'P4 near-miss: vLoc.Nope (no such field) stays unbound';
  ID_P5 = 'P5 the inline var member type (XA: Integer, line 55) has exactly one type_use ref (no double walk)';
  ID_X1 = 'X1 classic local inline record: LA = uLocRec.UseIt.vLoc.LA, parent the local';
  ID_X2 = 'X2 vLoc.LA (line 50) bound to uLocRec.UseIt.vLoc.LA';
  ID_X3 = 'X3 vLoc.LA inside the nested routine (line 46) bound to the outer local field';
  ID_X4 = 'X4 nested routine local: IA = uLocRec.UseIt.Inner.vIn.IA';
  ID_X5 = 'X5 vIn.IA (line 45) bound';
  ID_X6 = 'X6 grouped vP, vQ: one member set under the first name (uLocRec.UseIt.vP.PA)';
  ID_X7 = 'X7 vP.PA (line 51) bound';
  ID_X8 = 'X8 method local: MA = uLocRec.TWorker.Run.vM.MA';
  ID_X9 = 'X9 vM.MA (line 21) bound';
  ID_X10 = 'X10 inline var statement: XA = uLocRec.UseIt.vI.XA (no unit-level orphan uLocRec.XA)';
  ID_X11 = 'X11 vI.XA (line 57) bound';
  ID_X12 = 'X12 the classic local record member type (LA: Integer, line 31) gets its type_use ref';
  ID_X16 = 'X16 anonymous method''s own var section: LB = uLocRec.UseLambda.vLa.LB (locals of a lambda belong to the named routine)';
  ID_X17 = 'X17 vLa.LB inside the anonymous method (line 73) bound';
  ID_X18 = 'X18 inline var inside the anonymous method: LC = uLocRec.UseLambda.vLi.LC';
  ID_X19 = 'X19 vLi.LC (line 77) bound';
  ID_P6 = 'P6 a real call PReal(@AValue) keeps its call edge -> uLocCast.PReal';
  ID_P7 = 'P7 a nested routine call PNested(@AValue) keeps its call edge';
  ID_P8 = 'P8 near-miss: PLocBytes in a routine that does not declare it stays unbound, no edge';
  ID_P9 = 'P9 ref_types keeps the cast type of the local cast (uLocCast.FromLocal.PLocBytes/cast)';
  ID_P10 = 'P10 the member through the local cast: B (line 34) bound to uLocCast.FromLocal.TLocBytes.B';
  ID_X13 = 'X13 PLocBytes(@AValue)^ (line 34) bound to the local type uLocCast.FromLocal.PLocBytes, no call edge';
  ID_X14 = 'X14 PMemBytes(AMemory).B (line 44, the MStreams shape) bound to uLocCast.FromMem.PMemBytes, no call edge';
  ID_X15 = 'X15 POutBytes in a nested routine (line 56) bound to the OUTER routine''s local type';
  ID_P11 = 'P11 near-miss: an UNBOUND PLocBytes(...) (no symbol_id) still scores calls PLocBytes (unbound)';
  ID_X20 = 'X20 Result := TMyEnum(I) is a cast: uEnumCast.ToEnum is effect-free, no witness';
  ID_X21 = 'X21 its caller uEnumCast.CallsReal is effect-free too (no unbound callee inside)';
  ID_X22A = 'X22 uLocCast.FromLocal: the local-type cast PLocBytes(...) is not ''calls PLocBytes (unbound)''';
  ID_X22B = 'X22 uLocCast.FromMem: the local-type cast PMemBytes(...) is not ''calls PMemBytes (unbound)''';
  ID_X22C = 'X22 uLocCast.FromOuter.Inner: the local-type cast POutBytes(...) is not ''calls POutBytes (unbound)''';

function RefsOf(const pRefs: TTwinRows; const pUnit, pKind, pName: string; pLine: Integer): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to pRefs.Count - 1 do
    if pRefs.Cell(I, 'path').EndsWith(pUnit + '.pas', True) and SameText(pRefs.Cell(I, 'kind'), pKind) and SameText(pRefs.Cell(I, 'name'), pName) and (StrToIntDef(pRefs.Cell(I, 'line'), -1) = pLine) then
      Result:= Result + [I];
end;

function CountRefs(const pRefs: TTwinRows; const pUnit, pKind, pName: string; pLine: Integer): Integer;
begin
  Result:= Length(RefsOf(pRefs, pUnit, pKind, pName, pLine));
end;

function RefAt(const pRefs: TTwinRows; const pUnit, pKind, pName: string; pLine: Integer): Integer;
begin
  var Hit: TArray<Integer>:= RefsOf(pRefs, pUnit, pKind, pName, pLine);
  Result:= (if Length(Hit) = 1 then Hit[0] else -1);
end;

function ShowR(const pRefs: TTwinRows; pRow: Integer): string;
begin
  if pRow < 0 then
    Exit('<no single ref row>');
  Result:= 'sym=''' + pRefs.Cell(pRow, 'sym') + ''' edges=' + pRefs.Cell(pRow, 'edges') + ' edge_to=''' + pRefs.Cell(pRow, 'edge_to') + ''' rtype=''' + pRefs.Cell(pRow, 'rtype') + '''';
end;

function ShowF(const pFacts: TTwinRows; pRow: Integer): string;
begin
  if pRow < 0 then
    Exit('<no single symbol_facts row>');
  Result:= 'effect_free=' + pFacts.Cell(pRow, 'ef') + ' witness=''' + pFacts.Cell(pRow, 'w') + '''';
end;

/// <summary>The runner's Bound for a member-access ref: bound to the given qualified name.</summary>
procedure BoundMa(pRec: TC4Rec; const pId: string; const pRefs: TTwinRows; const pUnit, pName: string; pLine: Integer; const pQ: string);  // dl:ok data-clump@4d57 -- REVIEWED 2026-12-07 LINT168: test-helper signatures mirror the transcribed runner checks (record, query and name travel together by the 1:1 map to the runner); grouping them in a record would hide the map
begin
  var R: Integer:= RefAt(pRefs, pUnit, 'member-access', pName, pLine);
  pRec.Add(pId, (R >= 0) and SameText(pRefs.Cell(R, 'sym'), pQ), ShowR(pRefs, R));
end;

procedure NoEdgeCast(pRec: TC4Rec; const pId: string; const pRefs: TTwinRows; const pName: string; pLine: Integer; const pQ: string);
begin
  var R: Integer:= RefAt(pRefs, 'uLocCast', 'call', pName, pLine);
  pRec.Add(pId, (R >= 0) and SameText(pRefs.Cell(R, 'sym'), pQ) and (pRefs.Cell(R, 'edges') = '0'), ShowR(pRefs, R));
end;

procedure OneField(pRec: TC4Rec; const pId: string; const pSyms: TTwinRows; const pName, pQ, pParent: string);
begin
  var Hit: TArray<Integer>:= nil;
  for var I: Integer:= 0 to pSyms.Count - 1 do
    if SameText(pSyms.Cell(I, 'kind'), 'field') and SameText(pSyms.Cell(I, 'name'), pName) and pSyms.Cell(I, 'path').EndsWith('uLocRec.pas', True) then
      Hit:= Hit + [I];
  var Detail: string:= 'rows=' + IntToStr(Length(Hit));
  for var H: Integer in Hit do
    Detail:= Detail + ' q=''' + pSyms.Cell(H, 'q') + ''' parent=''' + pSyms.Cell(H, 'parent') + ''' pkind=''' + pSyms.Cell(H, 'pkind') + '''';
  pRec.Add(pId, (Length(Hit) = 1) and SameText(pSyms.Cell(Hit[0], 'q'), pQ) and SameText(pSyms.Cell(Hit[0], 'parent'), pParent) and SameText(pSyms.Cell(Hit[0], 'pkind'), 'local_var'), Detail);
end;

procedure NotUnbound(pRec: TC4Rec; const pId: string; const pFacts: TTwinRows; const pQ, pCast: string);
begin
  var F: Integer:= S7One(pFacts, ['q', pQ]);
  pRec.Add(pId, (F >= 0) and not TRegEx.IsMatch(pFacts.Cell(F, 'w'), 'calls ' + pCast + ' \(unbound', [roIgnoreCase]), ShowF(pFacts, F));
end;
procedure TDLT4cs7ExtParse2Test.SetupFixture;  // dl:ok duplicate-code@7ecc -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7parse2');
  try
    var Log: string;
    FRec.Add(ID_IX, S7IndexFixture(Fx, 'tests\fixtures\v168\parse2', Log), Log);
    var Syms: TTwinRows:= S7Sql(Fx, 'SELECT s.kind AS kind, s.name AS name, s.qualified_name AS q, s.start_line AS line, COALESCE(p.qualified_name, '''') AS parent, COALESCE(p.kind, '''') AS pkind, f.path AS path FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id JOIN files f ON f.id = s.file_id');
    FRec.Add(ID_INS1, Syms.Count >= 30, 'got ' + IntToStr(Syms.Count));  // dl:ok magic-literal@8889 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Refs: TTwinRows:= S7Sql(Fx, 'SELECT r.id AS id, r.kind AS kind, r.name_text AS name, r.start_line AS line, f.path AS path, COALESCE(s.qualified_name, '''') AS sym, (SELECT COUNT(*) FROM call_edges ce WHERE ce.ref_id = r.id) AS edges, COALESCE((SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id WHERE ce.ref_id = r.id), '''') AS edge_to, COALESCE((SELECT rt.type_qname || ''/'' || rt.via FROM ref_types rt WHERE rt.ref_id = r.id), '''') AS rtype FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id');
    FRec.Add(ID_INS2, Refs.Count >= 40, 'got ' + IntToStr(Refs.Count));  // dl:ok large-magic-number@d545, magic-literal@d545 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    // ---- P2-1 (uLocRec.pas)
    BoundMa(FRec, ID_P1, Refs, 'uLocRec', 'NA', 52, 'uLocRec.UseIt.TNamedLoc.NA');  // dl:ok large-magic-number@43a3 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P2, Syms.CountWhere(['q', 'uLocRec.UseIt.vLoc', 'kind', 'local_var', 'parent', 'uLocRec.UseIt']) = 1, 'vLoc rows=' + IntToStr(Syms.CountWhere(['q', 'uLocRec.UseIt.vLoc'])));
    FRec.Add(ID_P3, Syms.CountWhere(['parent', 'uLocRec.UseIt.vInt']) = 0, 'children of vInt=' + IntToStr(Syms.CountWhere(['parent', 'uLocRec.UseIt.vInt'])));
    var Nope: Integer:= RefAt(Refs, 'uLocRec', 'member-access', 'Nope', 53);  // dl:ok large-magic-number@8de9 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P4, (Nope >= 0) and (Refs.Cell(Nope, 'sym') = ''), ShowR(Refs, Nope));
    FRec.Add(ID_P5, CountRefs(Refs, 'uLocRec', 'type_use', 'Integer', 55) = 1, 'rows=' + IntToStr(CountRefs(Refs, 'uLocRec', 'type_use', 'Integer', 55)));  // dl:ok large-magic-number@400a -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    OneField(FRec, ID_X1, Syms, 'LA', 'uLocRec.UseIt.vLoc.LA', 'uLocRec.UseIt.vLoc');
    BoundMa(FRec, ID_X2, Refs, 'uLocRec', 'LA', 50, 'uLocRec.UseIt.vLoc.LA');
    BoundMa(FRec, ID_X3, Refs, 'uLocRec', 'LA', 46, 'uLocRec.UseIt.vLoc.LA');  // dl:ok large-magic-number@ba7b -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    OneField(FRec, ID_X4, Syms, 'IA', 'uLocRec.UseIt.Inner.vIn.IA', 'uLocRec.UseIt.Inner.vIn');
    BoundMa(FRec, ID_X5, Refs, 'uLocRec', 'IA', 45, 'uLocRec.UseIt.Inner.vIn.IA');  // dl:ok large-magic-number@8e0a -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    OneField(FRec, ID_X6, Syms, 'PA', 'uLocRec.UseIt.vP.PA', 'uLocRec.UseIt.vP');
    BoundMa(FRec, ID_X7, Refs, 'uLocRec', 'PA', 51, 'uLocRec.UseIt.vP.PA');  // dl:ok large-magic-number@4918 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    OneField(FRec, ID_X8, Syms, 'MA', 'uLocRec.TWorker.Run.vM.MA', 'uLocRec.TWorker.Run.vM');
    BoundMa(FRec, ID_X9, Refs, 'uLocRec', 'MA', 21, 'uLocRec.TWorker.Run.vM.MA');  // dl:ok large-magic-number@604c -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    OneField(FRec, ID_X10, Syms, 'XA', 'uLocRec.UseIt.vI.XA', 'uLocRec.UseIt.vI');
    BoundMa(FRec, ID_X11, Refs, 'uLocRec', 'XA', 57, 'uLocRec.UseIt.vI.XA');  // dl:ok large-magic-number@9273 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_X12, CountRefs(Refs, 'uLocRec', 'type_use', 'Integer', 31) = 1, 'rows=' + IntToStr(CountRefs(Refs, 'uLocRec', 'type_use', 'Integer', 31)));  // dl:ok large-magic-number@180e -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    OneField(FRec, ID_X16, Syms, 'LB', 'uLocRec.UseLambda.vLa.LB', 'uLocRec.UseLambda.vLa');
    BoundMa(FRec, ID_X17, Refs, 'uLocRec', 'LB', 73, 'uLocRec.UseLambda.vLa.LB');  // dl:ok large-magic-number@2a05 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    OneField(FRec, ID_X18, Syms, 'LC', 'uLocRec.UseLambda.vLi.LC', 'uLocRec.UseLambda.vLi');
    BoundMa(FRec, ID_X19, Refs, 'uLocRec', 'LC', 77, 'uLocRec.UseLambda.vLi.LC');  // dl:ok large-magic-number@0486 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    // ---- P2-2 (uLocCast.pas)
    var Pr: Integer:= RefAt(Refs, 'uLocCast', 'call', 'PReal', 76);  // dl:ok large-magic-number@fccc -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P6, (Pr >= 0) and (Refs.Cell(Pr, 'edges') = '1') and SameText(Refs.Cell(Pr, 'edge_to'), 'uLocCast.PReal'), ShowR(Refs, Pr));
    var Pn: Integer:= RefAt(Refs, 'uLocCast', 'call', 'PNested', 76);  // dl:ok large-magic-number@4e99 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P7, (Pn >= 0) and (Refs.Cell(Pn, 'edges') = '1') and SameText(Refs.Cell(Pn, 'edge_to'), 'uLocCast.CallsReal.PNested'), ShowR(Refs, Pn));
    var Ns: Integer:= RefAt(Refs, 'uLocCast', 'call', 'PLocBytes', 81);  // dl:ok large-magic-number@301e -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P8, (Ns >= 0) and (Refs.Cell(Ns, 'sym') = '') and (Refs.Cell(Ns, 'edges') = '0'), ShowR(Refs, Ns));
    var Lc: Integer:= RefAt(Refs, 'uLocCast', 'call', 'PLocBytes', 34);  // dl:ok large-magic-number@b2e8 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P9, (Lc >= 0) and SameText(Refs.Cell(Lc, 'rtype'), 'uLocCast.FromLocal.PLocBytes/cast'), ShowR(Refs, Lc));
    BoundMa(FRec, ID_P10, Refs, 'uLocCast', 'B', 34, 'uLocCast.FromLocal.TLocBytes.B');  // dl:ok large-magic-number@e143 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    NoEdgeCast(FRec, ID_X13, Refs, 'PLocBytes', 34, 'uLocCast.FromLocal.PLocBytes');  // dl:ok large-magic-number@ea8a -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    NoEdgeCast(FRec, ID_X14, Refs, 'PMemBytes', 44, 'uLocCast.FromMem.PMemBytes');  // dl:ok large-magic-number@0c51 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    NoEdgeCast(FRec, ID_X15, Refs, 'POutBytes', 56, 'uLocCast.FromOuter.POutBytes');  // dl:ok large-magic-number@faa7 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    // ---- P2-3 purity (uEnumCast.pas + uLocCast.pas)
    var Facts: TTwinRows:= S7Sql(Fx, 'SELECT s.qualified_name AS q, f.effect_free AS ef, COALESCE(f.effect_witness, '''') AS w FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id');
    var Nis: Integer:= S7One(Facts, ['q', 'uLocCast.NotInScope']);
    FRec.Add(ID_P11, (Nis >= 0) and SameText(Facts.Cell(Nis, 'w'), 'calls PLocBytes (unbound)'), ShowF(Facts, Nis));
    var Te: Integer:= S7One(Facts, ['q', 'uEnumCast.ToEnum']);
    FRec.Add(ID_X20, (Te >= 0) and (Facts.Cell(Te, 'ef') = '1') and (Facts.Cell(Te, 'w') = ''), ShowF(Facts, Te));
    var Cr: Integer:= S7One(Facts, ['q', 'uEnumCast.CallsReal']);
    FRec.Add(ID_X21, (Cr >= 0) and (Facts.Cell(Cr, 'ef') = '1'), ShowF(Facts, Cr));
    NotUnbound(FRec, ID_X22A, Facts, 'uLocCast.FromLocal', 'PLocBytes');
    NotUnbound(FRec, ID_X22B, Facts, 'uLocCast.FromMem', 'PMemBytes');
    NotUnbound(FRec, ID_X22C, Facts, 'uLocCast.FromOuter.Inner', 'POutBytes');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7ExtParse2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7ExtParse2Test.T4cs7ExtParse2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7ExtParse2Check', [ID_IX, ID_INS1, ID_INS2, ID_P1, ID_P2, ID_P3, ID_P4, ID_P5, ID_X1, ID_X2, ID_X3, ID_X4, ID_X5, ID_X6, ID_X7, ID_X8, ID_X9, ID_X10, ID_X11, ID_X12, ID_X16, ID_X17, ID_X18, ID_X19, ID_P6, ID_P7, ID_P8, ID_P9, ID_P10, ID_X13, ID_X14, ID_X15, ID_P11, ID_X20, ID_X21, ID_X22A, ID_X22B, ID_X22C]);
  TDUnitX.RegisterTestFixture(TDLT4cs7ExtParse2Test);

end.
