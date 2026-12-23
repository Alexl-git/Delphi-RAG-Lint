unit DLT.V250idxguard25.Guards;

/// <summary>IDXGUARD25 (owner ruling O-FP8, index guard tier 2): index-possibly-out-of-range proves four more
/// shapes and goes silent on them -- (T2a) two arrays a routine of the same file leaves the same length
/// (`Areas := Rows(n, IDs)`, appends to Result and an out parameter in one statement list); (T2b) a count
/// read after the for loop that stepped it at most once per trip, and twin for loops (same header, same step
/// condition) where the first one counted the size; (T2c) a `while not X.Eof` walk over an array sized by
/// X.RecordCount with one X.Next and one step per trip, X a memtable / client dataset or fetched in full (FetchAll)
/// first -- a plain query stays a finding (on-demand fetch can undercount RecordCount). Every shape has a firing control in the same fixture
/// (a sizer one short, a conditional append, a write after the loop, another step condition, a fixed size,
/// a Filtered change, a Post in the walk).</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>IDXGUARD25 checks over two generated fixture units (T2, T3).</summary>
  [TestFixture]
  [Category('v250idxguard25')]
  TDLTV250IdxguardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixtures, runs the engine once per unit and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250IdxguardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.Engine,
  DLT.TwinKit;

const
  CRule = 'index-possibly-out-of-range';
  CT2: TArray<string> = [
    'unit T2;', '', 'interface', '', 'uses', '  Data.DB;', '', 'type', '  TIntArr = TArray<Integer>;', '',
    'procedure A1(n: Integer);', 'procedure A2(n: Integer);', 'procedure B1(const B: TBytes);',
    'procedure B2(const B: TBytes);', 'procedure C1(DS: TFDMemTable);', 'procedure C2(DS: TFDMemTable);',
    'procedure C3(DS: TFDMemTable);', '', 'implementation', '',
    'function Rows(n: Integer; out AIDs: TIntArr): TIntArr;', 'begin', '  SetLength(Result, n);',
    '  SetLength(AIDs, n);', 'end;', '', 'function RowsShort(n: Integer; out AIDs: TIntArr): TIntArr;', 'begin',
    '  SetLength(Result, n);', '  SetLength(AIDs, n - 1);', 'end;', '', 'procedure A1(n: Integer);', 'var',
    '  Areas, IDs: TIntArr;', '  i, X: Integer;', 'begin', '  Areas:= Rows(n, IDs);',
    '  for i:= 0 to High(Areas) do X:= IDs[i];', 'end;', '', 'procedure A2(n: Integer);', 'var',
    '  Areas, IDs: TIntArr;', '  i, X: Integer;', 'begin', '  Areas:= RowsShort(n, IDs);',
    '  for i:= 0 to High(Areas) do X:= IDs[i];', 'end;', '', 'procedure B1(const B: TBytes);', 'var',
    '  L: TIntArr;', '  i, k: Integer;', 'begin', '  SetLength(L, Length(B));', '  k:= 0;',
    '  for i:= 0 to High(B) do', '    if B[i] = 10 then', '    begin', '      L[k]:= i;', '      Inc(k);',
    '    end;', 'end;', '', 'procedure B2(const B: TBytes);', 'var', '  L: TIntArr;', '  i, k: Integer;', 'begin',
    '  SetLength(L, Length(B));', '  k:= 0;', '  for i:= 0 to High(B) do', '    if B[i] = 10 then', '    begin',
    '      L[k]:= i;', '      Inc(k);', '      Inc(k);', '    end;', 'end;', '', 'procedure C1(DS: TFDMemTable);',
    'var', '  A: TIntArr;', '  i: Integer;', 'begin', '  SetLength(A, DS.RecordCount);', '  i:= 0;', '  DS.First;',
    '  while not DS.Eof do', '  begin', '    A[i]:= DS.Fields[0].AsInteger;', '    Inc(i);', '    DS.Next;',
    '  end;', 'end;', '', 'procedure C2(DS: TFDMemTable);', 'var', '  A: TIntArr;', '  i: Integer;', 'begin',
    '  SetLength(A, 10);', '  i:= 0;', '  DS.First;', '  while not DS.Eof do', '  begin',
    '    A[i]:= DS.Fields[0].AsInteger;', '    Inc(i);', '    DS.Next;', '  end;', 'end;', '',
    'procedure C3(DS: TFDMemTable);', 'var', '  A: TIntArr;', '  i: Integer;', 'begin',
    '  SetLength(A, DS.RecordCount);', '  DS.Filtered:= False;', '  i:= 0;', '  DS.First;', '  while not DS.Eof do',
    '  begin', '    A[i]:= DS.Fields[0].AsInteger;', '    Inc(i);', '    DS.Next;', '  end;', 'end;', '',
    'procedure C4(DS: TFDQuery);', 'var', '  A: TIntArr;', '  i: Integer;', 'begin',
    '  SetLength(A, DS.RecordCount);', '  i:= 0;', '  DS.First;', '  while not DS.Eof do', '  begin',
    '    A[i]:= DS.Fields[0].AsInteger;', '    Inc(i);', '    DS.Next;', '  end;', 'end;', '',
    'procedure C5(DS: TFDQuery);', 'var', '  A: TIntArr;', '  i: Integer;', 'begin', '  DS.FetchAll;',
    '  SetLength(A, DS.RecordCount);', '  i:= 0;', '  DS.First;', '  while not DS.Eof do', '  begin',
    '    A[i]:= DS.Fields[0].AsInteger;', '    Inc(i);', '    DS.Next;', '  end;', 'end;', '', 'end.'];
  CT3: TArray<string> = [
    'unit T3;', '', 'interface', '', 'uses', '  Data.DB;', '', 'type', '  TIntArr = TArray<Integer>;', '',
    'procedure D1(const S: TBytes);', 'procedure D2(const S: TBytes);', 'function E1(const B: TBytes): Integer;',
    'function E2(const B: TBytes): Integer;', 'procedure F1(T: TClientDataSet);',
    'function G1(T: TDataSet; P: Integer): Integer;', 'function G2(T: TDataSet; P: Integer): Integer;',
    'procedure D3(const S: TBytes);', '', 'implementation', '', 'procedure D1(const S: TBytes);', 'var',
    '  LL: TIntArr;', 'begin', '  var N: Integer:= Length(S);', '  SetLength(LL, N + 1);', '  var L: Integer:= 0;',
    '  for var I: Integer:= 0 to N - 1 do', '    if S[I] = 10 then', '    begin', '      LL[L]:= I;',
    '      Inc(L);', '    end;', '  LL[L]:= N;', 'end;', '', 'procedure D2(const S: TBytes);', 'var',
    '  LL: TIntArr;', 'begin', '  var N: Integer:= Length(S);', '  SetLength(LL, N);', '  var L: Integer:= 0;',
    '  for var I: Integer:= 0 to N - 1 do', '    if S[I] = 10 then', '      Inc(L);', '  LL[L]:= N;', 'end;', '',
    'procedure D3(const S: TBytes);', 'var', '  LL: TIntArr;', '  I, L, N: Integer;', 'begin', '  N:= Length(S);',
    '  SetLength(LL, N + 1);', '  L:= 0;', '  for I:= 0 to N - 1 do', '    if S[I] = 10 then', '      Inc(L);',
    '  L:= L + 1;', '  LL[L]:= N;', 'end;', '', 'function E1(const B: TBytes): Integer;', 'var', '  LS: TIntArr;',
    '  I, J, Cnt, N: Integer;', 'begin', '  N:= Length(B);', '  Cnt:= 1;', '  for I:= 0 to N - 1 do',
    '    if B[I] = 10 then Inc(Cnt);', '  SetLength(LS, Cnt + 1);', '  J:= 1;', '  for I:= 0 to N - 1 do',
    '    if B[I] = 10 then begin LS[J]:= I + 1; Inc(J); end;', '  Result:= LS[0];', 'end;', '',
    'function E2(const B: TBytes): Integer;', 'var', '  LS: TIntArr;', '  I, J, Cnt, N: Integer;', 'begin',
    '  N:= Length(B);', '  Cnt:= 1;', '  for I:= 0 to N - 1 do', '    if B[I] = 10 then Inc(Cnt);',
    '  SetLength(LS, Cnt + 1);', '  J:= 1;', '  for I:= 0 to N - 1 do',
    '    if B[I] = 13 then begin LS[J]:= I + 1; Inc(J); end;', '  Result:= LS[0];', 'end;', '',
    'procedure F1(T: TClientDataSet);', 'var', '  Pick: TIntArr;', '  I, NB, Best: Integer;', 'begin',
    '  if T.RecordCount = 0 then Exit;', '  NB:= T.RecordCount;', '  SetLength(Pick, NB);',
    '  for I:= 0 to NB - 1 do Pick[I]:= 0;', '  T.DisableControls;', '  try', '    T.First;', '    I:= 0;',
    '    while not T.Eof do', '    begin', '      Best:= T.Fields[0].AsInteger;', '      Pick[I]:= Best;',
    '      T.Next;', '      Inc(I);', '    end;', '    T.First;', '    I:= 0;', '    while not T.Eof do',
    '    begin', '      if Pick[I] <> 0 then', '      begin', '        T.Edit;',
    '        T.Fields[1].AsInteger:= Pick[I];', '        T.Post;', '      end;', '      T.Next;', '      Inc(I);',
    '    end;', '  finally', '    T.EnableControls;', '  end;', 'end;', '',
    'function Rows(T: TDataSet; out AIDs: TIntArr): TIntArr;', 'begin', '  Result:= nil;', '  AIDs:= nil;',
    '  T.First;', '  while not T.Eof do', '  begin', '    if T.Fields[0].AsInteger > 0 then', '    begin',
    '      Result:= Result + [T.Fields[1].AsInteger];', '      AIDs:= AIDs + [T.Fields[2].AsInteger];', '    end;',
    '    T.Next;', '  end;', 'end;', '', 'function RowsBad(T: TDataSet; out AIDs: TIntArr): TIntArr;', 'begin',
    '  Result:= nil;', '  AIDs:= nil;', '  T.First;', '  while not T.Eof do', '  begin',
    '    if T.Fields[0].AsInteger > 0 then', '    begin', '      Result:= Result + [T.Fields[1].AsInteger];',
    '      if T.Fields[3].AsInteger > 0 then AIDs:= AIDs + [T.Fields[2].AsInteger];', '    end;', '    T.Next;',
    '  end;', 'end;', '', 'function G1(T: TDataSet; P: Integer): Integer;', 'var', '  LIDs, LAreas: TIntArr;',
    '  I: Integer;', 'begin', '  LAreas:= Rows(T, LIDs);', '  for I:= 0 to High(LAreas) do',
    '    if LAreas[I] = P then Exit(LIDs[I]);', '  Result:= 0;', 'end;', '',
    'function G2(T: TDataSet; P: Integer): Integer;', 'var', '  LIDs, LAreas: TIntArr;', '  I: Integer;', 'begin',
    '  LAreas:= RowsBad(T, LIDs);', '  for I:= 0 to High(LAreas) do', '    if LAreas[I] = P then Exit(LIDs[I]);',
    '  Result:= 0;', 'end;', '', 'end.'];

{ The report lines of the rule's findings in a lint run, as `,l1,l2,..,` (text order). }
function FindingLines(const pOut: string): string;
const
  CExt = '.pas:';
var
  Line: string;
  P: Integer;
  Sb: TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    Sb.Append(',');
    for Line in pOut.Split([#10]) do
    begin
      P:= Pos(CExt, Line);
      if (P > 0) and ContainsStr(Line, CRule) then
        Sb.Append(Copy(Line, P + Length(CExt), Pos(':', Line, P + Length(CExt)) - P - Length(CExt))).Append(',');
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

procedure TDLTV250IdxguardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250idxguard25');
  try
    Fx.Put('t2\T2.pas', String.Join(#13#10, CT2));
    Fx.Put('t3\T3.pas', String.Join(#13#10, CT3));
    var R2: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('t2\T2.pas'), '--rule', CRule, '--no-budget']);
    var R3: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('t3\T3.pas'), '--rule', CRule, '--no-budget']);
    var L2: string:= FindingLines(R2.StdOut);
    var L3: string:= FindingLines(R3.StdOut);
    { T2a: callee lock-step sizers }
    FRec.Add('t2a: out param sized like Result is silent', not ContainsStr(L2, ',39,'), 'T2 lines ' + L2);
    FRec.Add('t2a: control, sizer one short fires', ContainsStr(L2, ',48,'), 'T2 lines ' + L2);
    FRec.Add('t2a: appends to Result and out param in one list are silent', not ContainsStr(L3, ',174,'), 'T3 lines ' + L3);
    FRec.Add('t2a: control, conditional append fires', ContainsStr(L3, ',185,'), 'T3 lines ' + L3);
    { T2b: counting arguments }
    FRec.Add('t2b: conditional step inside the loop stays silent', not ContainsStr(L2, ',57,') and not ContainsStr(L2, ',59,'), 'T2 lines ' + L2);
    FRec.Add('t2b: control, two steps per trip fires', ContainsStr(L2, ',72,'), 'T2 lines ' + L2);
    FRec.Add('t2b: count read after its loop is silent', not ContainsStr(L3, ',33,'), 'T3 lines ' + L3);
    FRec.Add('t2b: control, size one short after the loop fires', ContainsStr(L3, ',47,'), 'T3 lines ' + L3);
    FRec.Add('t2b: control, write after the loop fires', ContainsStr(L3, ',62,'), 'T3 lines ' + L3);
    FRec.Add('t2b: twin loops with the counting condition are silent', not ContainsStr(L3, ',76,'), 'T3 lines ' + L3);
    FRec.Add('t2b: control, twin loop with another condition fires', ContainsStr(L3, ',92,'), 'T3 lines ' + L3);
    { T2c: dataset walks }
    FRec.Add('t2c: walk over RecordCount is silent', not ContainsStr(L2, ',88,'), 'T2 lines ' + L2);
    FRec.Add('t2c: walk through n := RecordCount is silent', not ContainsStr(L3, ',110,'), 'T3 lines ' + L3);
    FRec.Add('t2c: control, fixed size fires', ContainsStr(L2, ',104,'), 'T2 lines ' + L2);
    FRec.Add('t2c: control, Filtered changed fires', ContainsStr(L2, ',121,'), 'T2 lines ' + L2);
    FRec.Add('t2c: control, Post in the walk fires', ContainsStr(L3, ',119,'), 'T3 lines ' + L3);
    FRec.Add('t2c: control, plain query (on-demand fetch) fires', ContainsStr(L2, ',137,'), 'T2 lines ' + L2);
    FRec.Add('t2c: query after FetchAll is silent', not ContainsStr(L2, ',154,'), 'T2 lines ' + L2);
    { exact sets: nothing else moved }
    FRec.Add('t2: exact findings', L2 = ',48,72,104,121,137,', 'T2 lines ' + L2);
    FRec.Add('t3: exact findings', L3 = ',47,62,92,119,185,', 'T3 lines ' + L3);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250IdxguardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250IdxguardTest.V250IdxguardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250IdxguardCheck', ['t2a: out param sized like Result is silent', 't2a: control, sizer one short fires',
    't2a: appends to Result and out param in one list are silent', 't2a: control, conditional append fires',
    't2b: conditional step inside the loop stays silent', 't2b: control, two steps per trip fires',
    't2b: count read after its loop is silent', 't2b: control, size one short after the loop fires',
    't2b: control, write after the loop fires', 't2b: twin loops with the counting condition are silent',
    't2b: control, twin loop with another condition fires', 't2c: walk over RecordCount is silent',
    't2c: walk through n := RecordCount is silent', 't2c: control, fixed size fires', 't2c: control, Filtered changed fires',
    't2c: control, Post in the walk fires', 't2c: control, plain query (on-demand fetch) fires',
    't2c: query after FetchAll is silent', 't2: exact findings', 't3: exact findings']);
  TDUnitX.RegisterTestFixture(TDLTV250IdxguardTest);

end.
