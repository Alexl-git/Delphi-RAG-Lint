unit DLT.T4bs4.BkExtra;

/// <summary>Twin of run_v152_BK-EXTRA.ps1: BK-EXTRA: the noreturn directive fact (B08), the attributes table with decorated symbol, argument text and position (B09), and ref_receivers through a postfix dereference (B12).</summary>
/// <remarks>Same 24 checks as the runner (one test per Check line). Two units (fixtures\uAttr.pas.txt, uDr.pas.txt) are written under the scratch folder and indexed there; sql rows are mapped onto column names by TT3.Sql. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-EXTRA.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4BkExtraTest = class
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
    procedure T1BkExtraCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4BkExtraTest.SetupFixture;  // dl:ok cyclomatic-complexity@b16a -- REVIEWED 2026-12-06 DTEST4B: one SetupFixture mirrors the 24 sequential checks of the runner; splitting it would break the 1:1 check order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4bke');
  try
    Fx.Put('src\uAttr.pas', TT4s.Fix('uAttr.pas.txt'));
    Fx.Put('src\uDr.pas', TT4s.Fix('uDr.pas.txt'));
    var Db: string:= Fx.P('bk.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add('index built', TFile.Exists(Db));
    // B08 noreturn fact
    for var Q: string in ['uAttr.Fail', 'uAttr.Fail2', 'uAttr.TFoo.Die'] do
    begin
      var R: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT directives FROM symbols WHERE qualified_name = ''' + Q + ''' AND kind <> ''param''');  // dl:ok sql-injection-concat@5a53 -- REVIEWED 2026-12-06 DTEST4B: fixture-constant qualified name in a test query against a scratch DB
      FRec.Add('B08 ' + Q + ' directives has noreturn', (R.Count >= 1) and TT4s.Rx(' ' + R.Cell(0, 'directives') + ' ', ' noreturn '), '(' + R.Cell(0, 'directives') + ')');
    end;
    var Pl: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT directives FROM symbols WHERE qualified_name = ''uAttr.Plain''');
    FRec.Add('B08 control: Plain has no noreturn', (Pl.Count = 1) and not TT4s.Rx(Pl.Cell(0, 'directives'), 'noreturn'));
    // B09 attributes table
    var T: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT name FROM sqlite_master WHERE type = ''table'' AND name = ''attributes''');
    FRec.Add('B09 table attributes exists', T.Count = 1);
    var AttrQ: string:= 'SELECT a.attr_name, a.arg_text, a.line, a.col, s.qualified_name AS target, s.kind AS tkind FROM attributes a JOIN files f ON f.id = a.file_id LEFT JOIN symbols s ON s.id = a.symbol_id WHERE f.path LIKE ''%uAttr.pas'' ORDER BY a.line, a.col';
    var Rows: TTwinRows:= (if T.Count = 1 then TT3.Sql(Fx, Db, AttrQ) else Default(TTwinRows));
    var Has: TFunc<string, string, string, Integer>:=
      function(pName, pArg, pTarget: string): Integer
      begin
        Result:= 0;
        for var I: Integer:= 0 to Rows.Count - 1 do
          if (Rows.Cell(I, 'attr_name') = pName) and (Rows.Cell(I, 'arg_text') = pArg) and (Rows.Cell(I, 'target') = pTarget) then
            Inc(Result);
      end;
    var Ok: Boolean:= T.Count = 1;
    FRec.Add('B09 ComponentPlatforms -> TFoo, arg $FFFF', Ok and (Has('ComponentPlatforms', '$FFFF', 'uAttr.TFoo') = 1));
    FRec.Add('B09 Weak -> FOwner', Ok and (Has('Weak', '', 'uAttr.TFoo.FOwner') = 1));
    FRec.Add('B09 Weak -> F1 and F2 (multi-name field)', Ok and (Has('Weak', '', 'uAttr.TFoo.F1') = 1) and (Has('Weak', '', 'uAttr.TFoo.F2') = 1));
    FRec.Add('B09 Deprecated(''x'') -> Bar', Ok and (Has('Deprecated', '''x''', 'uAttr.TFoo.Bar') = 1));
    FRec.Add('B09 Ref -> param A of Bar (decl)', Ok and (Has('Ref', '', 'uAttr.TFoo.Bar.A') >= 1));
    FRec.Add('B09 A1 -> Baz (list, bare)', Ok and (Has('A1', '', 'uAttr.TFoo.Baz') = 1));
    FRec.Add('B09 A2(''q'', 2) -> Baz (list, args)', Ok and (Has('A2', '''q'', 2', 'uAttr.TFoo.Baz') = 1));
    FRec.Add('B09 S1 + S2(1) stacked -> property V', Ok and (Has('S1', '', 'uAttr.TFoo.V') = 1) and (Has('S2', '1', 'uAttr.TFoo.V') = 1));
    FRec.Add('B09 Hidden -> Plain', Ok and (Has('Hidden', '', 'uAttr.Plain') = 1));
    var WCnt: Integer:= 0;
    var WLine: string:= '';
    var Orph: Integer:= 0;
    var Lines: TArray<string>:= TFile.ReadAllLines(Fx.P('src\uAttr.pas'));
    var ImplLine: Integer:= 0;
    for var I: Integer:= 0 to High(Lines) do
      if (ImplLine = 0) and (Lines[I] = 'implementation') then
        ImplLine:= I + 1;
    for var I: Integer:= 0 to Rows.Count - 1 do
    begin
      if (Rows.Cell(I, 'attr_name') = 'Weak') and (Rows.Cell(I, 'target') = 'uAttr.TFoo.FOwner') then
      begin
        Inc(WCnt);
        WLine:= Rows.Cell(I, 'line') + ':' + Rows.Cell(I, 'col');
      end;
      if (Rows.Cell(I, 'target') = '') and (StrToIntDef(Rows.Cell(I, 'line'), 0) < ImplLine) then
        Inc(Orph);
    end;
    FRec.Add('B09 Weak line/col = 13:6', Ok and (WCnt = 1) and (WLine = '13:6'), '(' + WLine + ')');
    FRec.Add('B09 no interface attribute row without a target', Ok and (Orph = 0), '(' + IntToStr(Orph) + ')');
    FRec.Add('B09 rows total = 12 (11 decl + impl-header Ref)', Ok and (Rows.Count = 12), '(' + IntToStr(Rows.Count) + ')');  // dl:ok magic-literal@92dc -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var P: string:= Fx.P('src\uAttr.pas');
    TFile.WriteAllText(P, TFile.ReadAllText(P, TEncoding.ASCII).Replace('[Hidden]', '[Hidden2]'), TEncoding.ASCII);
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var H: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT attr_name FROM attributes WHERE attr_name LIKE ''Hidden%''');
    FRec.Add('B09 reindex replaces rows (Hidden2 only)', Ok and (H.Count = 1) and (H.Cell(0, 'attr_name') = 'Hidden2'), '(' + IntToStr(H.Count) + ')');
    // B12 ref_receivers through a postfix deref
    var Rr: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT r.name_text AS member, r.start_line AS line, r.receiver_text AS rtext, v.name_text AS rcv, v.kind AS rkind FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN ref_receivers x ON x.ref_id = r.id LEFT JOIN refs v ON v.id = x.receiver_ref_id WHERE f.path LIKE ''%uDr.pas'' AND r.kind = ''member-access'' ORDER BY r.start_line');
    var DrLines: TArray<string>:= TFile.ReadAllLines(Fx.P('src\uDr.pas'));
    var RcvAt: TFunc<string, string>:=
      function(pNeedle: string): string
      begin
        Result:= '';
        var Ln: Integer:= -1;
        for var I: Integer:= 0 to High(DrLines) do
          if (Ln < 0) and DrLines[I].Contains(pNeedle) then
            Ln:= I + 1;
        var N: Integer:= 0;
        for var I: Integer:= 0 to Rr.Count - 1 do
          if StrToIntDef(Rr.Cell(I, 'line'), -2) = Ln then  // dl:ok magic-literal@8e6c -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
          begin
            Inc(N);
            Result:= Rr.Cell(I, 'rcv');
          end;
        if N <> 1 then
          Result:= '#' + IntToStr(N);
      end;
    FRec.Add('B12 control F().L -> F', RcvAt('F().L') = 'F');
    FRec.Add('B12 F()^.M -> F', RcvAt('F()^.M') = 'F');
    FRec.Add('B12 G(1, 2)^.N -> G', RcvAt('G(1, 2)^') = 'G');
    FRec.Add('B12 P^.M -> P', RcvAt('P^.M') = 'P');
    FRec.Add('B12 F^.N -> F', RcvAt('F^.N') = 'F');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4BkExtraTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4BkExtraTest.T1BkExtraCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BkExtraCheck', ['index built',
    'B08 uAttr.Fail directives has noreturn',
    'B08 uAttr.Fail2 directives has noreturn',
    'B08 uAttr.TFoo.Die directives has noreturn',
    'B08 control: Plain has no noreturn',
    'B09 table attributes exists',
    'B09 ComponentPlatforms -> TFoo, arg $FFFF',
    'B09 Weak -> FOwner',
    'B09 Weak -> F1 and F2 (multi-name field)',
    'B09 Deprecated(''x'') -> Bar',
    'B09 Ref -> param A of Bar (decl)',
    'B09 A1 -> Baz (list, bare)',
    'B09 A2(''q'', 2) -> Baz (list, args)',
    'B09 S1 + S2(1) stacked -> property V',
    'B09 Hidden -> Plain',
    'B09 Weak line/col = 13:6',
    'B09 no interface attribute row without a target',
    'B09 rows total = 12 (11 decl + impl-header Ref)',
    'B09 reindex replaces rows (Hidden2 only)',
    'B12 control F().L -> F',
    'B12 F()^.M -> F',
    'B12 G(1, 2)^.N -> G',
    'B12 P^.M -> P',
    'B12 F^.N -> F']);
  TDUnitX.RegisterTestFixture(TDLT4bs4BkExtraTest);

end.