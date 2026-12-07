unit DLT.T4bs5.BkUseedgesUsedInArgs;

/// <summary>Twin of run_v152_BK-USEEDGES_used_in_args.ps1 (1.52 BK-USEEDGES, use-edges phase 2): the 'Used in:' line of the hover agrees with `usages --rw` on Inc/Dec and var/out ARGUMENTS ([w] / [rw] / [w], a const argument stays [r]); T2 an indexed property write binds the setter (accessor SetItem, call edge), the read the getter; T6 a setter-less / getter-less property still carries a mode with no accessor; T4 a same-named property of another class owns no row and a receiver of unknown type binds nothing but is listed by name.</summary>
/// <remarks>Same 9 checks as the runner. The runner's FATAL exit-2 on a failed positive control (check 1) is the check-1 failure here. Fixtures: tests\dltester\areas\t4bs5\fixtures\useedges-*.txt (line numbers located by the { Xn } anchors, never hard-coded). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-USEEDGES_used_in_args.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5BkUseedgesTest = class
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
    procedure T1BkUseedgesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs5.Common;

type
  /// <summary>The member-access ref of one source line with its member_accesses row.</summary>
  TSite = record
    Count: Integer;
    Qn: string;
    Mode: string;
    Acc: string;
    Ak: string;
    Edge: string;
  end;

/// <summary>The member-access ref named pName at pLine of uC.pas.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The index DB.</param>
/// <param name="pLine">The source line.</param>
/// <param name="pName">The member name.</param>
/// <returns>The row count and the first row.</returns>
function Site(pFx: TC4Fx; const pDb: string; pLine: Integer; const pName: string): TSite;
begin
  var Q: string:= 'SELECT s.qualified_name AS qn, ma.mode AS mode, a.name AS acc, ma.accessor_kind AS ak, ' +
    '(SELECT t.name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id WHERE ce.ref_id = r.id) AS edge ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'LEFT JOIN member_accesses ma ON ma.ref_id = r.id LEFT JOIN symbols a ON a.id = ma.accessor_symbol_id ' +
    'WHERE f.path LIKE ''%\uC.pas'' AND r.start_line = ' + IntToStr(pLine) + ' AND r.kind = ''member-access'' AND r.name_text = ''' + pName + '''';
  var Rows: TTwinRows:= TT3.Sql(pFx, pDb, Q);
  Result.Count:= Rows.Count;
  if Rows.Count > 0 then
  begin
    Result.Qn:= Rows.Cell(0, 'qn');
    Result.Mode:= Rows.Cell(0, 'mode');
    Result.Acc:= Rows.Cell(0, 'acc');
    Result.Ak:= Rows.Cell(0, 'ak');
    Result.Edge:= Rows.Cell(0, 'edge');
  end;
end;

/// <summary>The 'Used in:' line of the md hover of a symbol ('' when none).</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The index DB.</param>
/// <param name="pQName">Qualified name.</param>
/// <returns>The line.</returns>
function UsedIn(pFx: TC4Fx; const pDb, pQName: string): string;
begin
  var Md: string:= TT3.Go(pFx, ['hover', '--qname', pQName, '--db', pDb, '--format', 'md']).StdOut;
  var M: TMatch:= TRegEx.Match(Md, '^.*Used in: .*$', [roMultiLine]);
  Result:= (if M.Success then M.Value.TrimRight([#13]) else '');
end;

/// <summary>The access letters of one routine of uC.TUser in a 'Used in:' line ('' when absent).</summary>
/// <param name="pLine">The 'Used in:' line.</param>
/// <param name="pRoutine">The routine.</param>
/// <returns>r, w, rw or ''.</returns>
function Entry(const pLine, pRoutine: string): string;
begin
  var M: TMatch:= TRegEx.Match(pLine, TRegEx.Escape('uC.TUser.' + pRoutine + ' (uC.pas) [') + '(r|w|rw)\]');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

/// <summary>1-based line of the single line holding an anchor.</summary>
/// <param name="pText">The source text.</param>
/// <param name="pAnchor">The anchor.</param>
/// <returns>The line number.</returns>
function LineOf(const pText, pAnchor: string): Integer;
begin
  Result:= TT3.LineOfText(pText, pAnchor);
end;

procedure TDLT4bs5BkUseedgesTest.SetupFixture;  // dl:ok cyclomatic-complexity@1ac6 -- REVIEWED 2026-12-06 DTEST4B: the whole runner script is replayed once in SetupFixture, a split would hide the runner order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5ue');
  try
    TT5.PutFix(Fx, 'useedges-uP.pas.txt', 'uP.pas');
    TT5.PutFix(Fx, 'useedges-uC.pas.txt', 'uC.pas');
    var Src: string:= Fx.Text('uC.pas');
    var I1: Integer:= LineOf(Src, '{ I1 ');
    var P1: Integer:= LineOf(Src, '{ P1 ');
    var P2: Integer:= LineOf(Src, '{ P2 ');
    var P3: Integer:= LineOf(Src, '{ P3 ');
    var P4: Integer:= LineOf(Src, '{ P4 ');
    var P5: Integer:= LineOf(Src, '{ P5 ');
    var P6: Integer:= LineOf(Src, '{ P6 ');
    var Db: string:= Fx.P('p.sqlite');
    TT3.Go(Fx, ['index', Fx.Work, '--db', Db]);
    var Used: string:= UsedIn(Fx, Db, 'uP.TAlpha.Cnt');
    var IncS: TSite:= Site(Fx, Db, I1, 'Cnt');
    FRec.Add('1 ReadIt [r] rendered; Inc site stored as a read of uP.TAlpha.Cnt',
      (Entry(Used, 'ReadIt') = 'r') and (IncS.Count = 1) and (IncS.Qn = 'uP.TAlpha.Cnt') and (IncS.Mode = 'read'), 'used=''' + Used + ''' inc=' + IncS.Qn + '/' + IncS.Mode);
    FRec.Add('2 Inc(FA.Cnt): IncIt [w]', Entry(Used, 'IncIt') = 'w', Used);
    FRec.Add('3 Bump(FA.Cnt) var: VarIt [rw]', Entry(Used, 'VarIt') = 'rw', Used);
    FRec.Add('4 Take(FA.Cnt) out: OutIt [w]', Entry(Used, 'OutIt') = 'w', Used);
    FRec.Add('5 NEGATIVE Show(FA.Cnt) const: ConstIt [r]', Entry(Used, 'ConstIt') = 'r', Used);
    var Rw: string:= TT3.Go(Fx, ['usages', '--name', 'Cnt', '--rw', '--db', Db, '--json']).StdOut;
    var Writers: TStringList:= TStringList.Create;
    try
      Writers.Sorted:= True;
      Writers.Duplicates:= dupIgnore;
      var B: Integer:= Rw.IndexOf('{');
      var J: TJSONValue:= (if B >= 0 then TJSONObject.ParseJSONValue(Rw.Substring(B, Rw.LastIndexOf('}') - B + 1)) else nil);
      try
        var Tg: TJSONValue:= (if J = nil then nil else J.FindValue('targets'));
        if Tg is TJSONArray then
          for var T: TJSONValue in TJSONArray(Tg) do
          begin
            var Ws: TJSONValue:= T.FindValue('writers');
            if Ws is TJSONArray then
              for var W: TJSONValue in TJSONArray(Ws) do
                Writers.Add(W.GetValue<string>('caller', '').Split(['.'])[High(W.GetValue<string>('caller', '').Split(['.']))]);
          end;
      finally
        J.Free;
      end;
      var WIn: TStringList:= TStringList.Create;
      try
        WIn.Sorted:= True;
        WIn.Duplicates:= dupIgnore;
        for var R: string in ['ReadIt', 'IncIt', 'VarIt', 'OutIt', 'ConstIt'] do
          if Entry(Used, R).Contains('w') then
            WIn.Add(R);
        Writers.Delimiter:= ',';
        Writers.StrictDelimiter:= True;
        WIn.Delimiter:= ',';
        WIn.StrictDelimiter:= True;
        FRec.Add('6 usages --rw writers == Used in w entries', (Writers.Count > 0) and (Writers.DelimitedText = WIn.DelimitedText),
          'rw=[' + Writers.DelimitedText + '] usedin=[' + WIn.DelimitedText + ']');
      finally
        WIn.Free;
      end;
    finally
      Writers.Free;
    end;
    var R1: TSite:= Site(Fx, Db, P1, 'Items');
    var R2: TSite:= Site(Fx, Db, P2, 'Items');
    FRec.Add('7 T2 Items[0] := 1 write via SetItem; Items[1] read via GetItem',
      (R1.Count = 1) and (R1.Mode = 'write') and (R1.Acc = 'SetItem') and (R1.Ak = 'method') and (R1.Edge = 'SetItem') and (R2.Count = 1) and (R2.Mode = 'read') and  // dl:ok boolean-expression-complexity@4a38 -- REVIEWED 2026-12-06 DTEST4B: one conjunction per runner Check expression, mirrors the runner line for line
      (R2.Acc = 'GetItem'), R1.Mode + '/' + R1.Acc + '/' + R1.Ak + '/' + R1.Edge + ' ' + R2.Mode + '/' + R2.Acc);
    var R3: TSite:= Site(Fx, Db, P3, 'RO');
    var R4: TSite:= Site(Fx, Db, P4, 'WO');
    FRec.Add('8 T6 RO write / WO read: moded, no accessor',
      (R3.Count = 1) and (R3.Qn = 'uP.TAlpha.RO') and (R3.Mode = 'write') and (R3.Acc = '') and (R4.Count = 1) and (R4.Qn = 'uP.TAlpha.WO') and (R4.Mode = 'read') and  // dl:ok boolean-expression-complexity@29e6 -- REVIEWED 2026-12-06 DTEST4B: one conjunction per runner Check expression, mirrors the runner line for line
      (R4.Acc = ''), R3.Qn + '/' + R3.Mode + '/' + R3.Acc + ' ' + R4.Qn + '/' + R4.Mode + '/' + R4.Acc);
    var R5: TSite:= Site(Fx, Db, P5, 'Flag');
    var R6: TSite:= Site(Fx, Db, P6, 'Flag');
    var Beta: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT COUNT(*) AS n FROM member_accesses ma JOIN symbols s ON s.id = ma.member_symbol_id WHERE s.qualified_name = ''uP.TBeta.Flag''');
    var Pj: string:= TT3.Go(Fx, ['usages', '--name', 'Flag', '--db', Db, '--json']).StdOut;
    var NameOnly: Integer:= 0;
    var B2: Integer:= Pj.IndexOf('{');
    var J2: TJSONValue:= (if B2 >= 0 then TJSONObject.ParseJSONValue(Pj.Substring(B2)) else nil);
    try
      for var K: string in ['reads', 'writes', 'calls'] do
      begin
        var Arr: TJSONValue:= (if J2 = nil then nil else J2.FindValue(K));
        if Arr is TJSONArray then
          for var E: TJSONValue in TJSONArray(Arr) do
            if E.GetValue<string>('file', '').EndsWith('\uC.pas') and (E.GetValue<Integer>('line', -1) = P6) and (E.GetValue<string>('resolution', '') = 'name-only') then
              Inc(NameOnly);
      end;
    finally
      J2.Free;
    end;
    FRec.Add('9 T4 A.Flag binds TAlpha only; TBeta.Flag unused; FU.Flag unbound but name-listed',
      (R5.Count = 1) and (R5.Qn = 'uP.TAlpha.Flag') and (R5.Mode = 'read') and (Beta.Cell(0, 'n') = '0') and (R6.Count = 1) and (R6.Qn = '') and (R6.Mode = '') and (NameOnly = 1),  // dl:ok boolean-expression-complexity@6bf3 -- REVIEWED 2026-12-06 DTEST4B: one conjunction per runner Check expression, mirrors the runner line for line
      'r5=' + R5.Qn + '/' + R5.Mode + ' beta=' + Beta.Cell(0, 'n') + ' r6=' + IntToStr(R6.Count) + '/' + R6.Qn + '/' + R6.Mode + ' byName=' + IntToStr(NameOnly));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5BkUseedgesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5BkUseedgesTest.T1BkUseedgesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BkUseedgesCheck', ['1 ReadIt [r] rendered; Inc site stored as a read of uP.TAlpha.Cnt', '2 Inc(FA.Cnt): IncIt [w]',
    '3 Bump(FA.Cnt) var: VarIt [rw]', '4 Take(FA.Cnt) out: OutIt [w]', '5 NEGATIVE Show(FA.Cnt) const: ConstIt [r]',
    '6 usages --rw writers == Used in w entries', '7 T2 Items[0] := 1 write via SetItem; Items[1] read via GetItem',
    '8 T6 RO write / WO read: moded, no accessor', '9 T4 A.Flag binds TAlpha only; TBeta.Flag unused; FU.Flag unbound but name-listed']);
  TDUnitX.RegisterTestFixture(TDLT4bs5BkUseedgesTest);

end.
