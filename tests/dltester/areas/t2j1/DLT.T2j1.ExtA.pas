unit DLT.T2j1.ExtA;

/// <summary>Twins of run_v156_EXTA1_facts.ps1 (the parser-emitted facts of the 1.56 extractor bump: noreturn, parameter mode, variant part, call literal arguments, read through `sql --json`) and run_v156_EXTATTR.ps1 (the `attribute` ref of a unit-qualified attribute, `find-callers` of an attribute class, the attributes table).</summary>
/// <remarks>Same expectations as the runners (positive controls and "no row" negatives included); the runners' -Exe positive-control mode against an older engine has no twin (the tester links the engine under test). The engine runs in-process; category t2j1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_EXTA1_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t2j1')]
  TDLT2j1ExtA1Test = class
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
    procedure J1ExtA1Check(const pId: string);
  end;

  /// <summary>run_v156_EXTATTR.ps1 twin.</summary>
  [TestFixture]
  [Category('t2j1')]
  TDLT2j1ExtAttrTest = class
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
    procedure J1ExtAttrCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.TwinKit;

const
  NoRow: array[0..4] of string = ('System.SysUtils.Beep', 'System.SysUtils.TAborter.Abort', 'uExtA1.Abort', 'uExtA1.Plain', 'uExtA1.TWorker.Go');
  Modes: array[0..38] of string = (
    'uExtA1.Modes.AVal', '', '0', 'uExtA1.Modes.AConst', 'const', '1', 'uExtA1.Modes.AVar', 'var', '2',
    'uExtA1.Modes.AOut', 'out', '3', 'uExtA1.Modes.ARef', 'constref', '4', 'uExtA1.Modes.ARef2', 'constref', '5',
    'uExtA1.Plain.X', '', '0', 'uExtA1.Plain.Y', '', '1', 'uExtA1.Fail.AText', 'const', '0',
    'uExtA1.TWorker.Stop.AWhy', 'const', '0', 'uExtA1.TWorker.Go.ACount', 'var', '0', 'uExtA1.UseCalls.DS', '', '0',
    'System.SysUtils.RaiseLastOSError.LastError', '', '0');
  Variants: array[0..9] of string = (
    'uExtA1.TShape.Width', '1', 'uExtA1.TShape.Height', '1', 'uExtA1.TShape.Radius', '2', 'uExtA1.TShape.Inner', '3', 'uExtA1.TShape.Outer', '4');
  Sigs: array[0..8] of string = (
    'FieldByName|DS|0/1|string|CODE', 'FieldByName|DS|0/1|const|FLD_NAME', 'Locate|DS|0/3|string|A;B', 'Locate|DS|1/3|number|5',
    'Plain||0/2|number|1', 'Plain||1/2|number|-2', 'FieldValues|DS|0/1|string|QTY', 'Format||0/2|string|%s''s', 'SetKind|Other|0/2|const|TKind.kB');

function RowsOf(const pRows: TTwinRows; const pCol, pValue: string): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if SameText(pRows.Cell(I, pCol), pValue) then
      Result:= Result + [I];
end;

function ModeCheckIds: TArray<string>;
begin
  Result:= nil;
  for var K: Integer:= 0 to (Length(Modes) div 3) - 1 do  // dl:ok magic-literal@c787 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    Result:= Result + ['B8-' + Modes[K * 3]];
end;

function VariantCheckIds: TArray<string>;
begin
  Result:= nil;
  for var K: Integer:= 0 to (Length(Variants) div 2) - 1 do
    Result:= Result + ['B2-' + Variants[K * 2]];
end;

function SigCheckIds: TArray<string>;
begin
  Result:= nil;
  for var S: string in Sigs do
    Result:= Result + ['C1-' + S];
end;

procedure TDLT2j1ExtA1Test.SetupFixture;  // dl:ok cyclomatic-complexity@5aa0 -- REVIEWED 2026-12-03 DTEST2j: one linear fixture routine holding the runner checks one after the other, as the .ps1 does
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2jexta1');
  try
    Fx.CopyFixture('tests\fixtures\v156-exta1');
    FRec.Add('index', TTwinKit.Eng(Fx, ['index', Fx.Work, '--db', Fx.Db]).ExitCode = 0, 'index did not exit 0');
    var X: TTwinRows:= TTwinKit.Sql(Fx, Fx.Db, 'SELECT s.qualified_name AS qn, s.kind AS kind, x.noreturn AS noreturn, x.variant_part AS vpart, x.variant_tag AS vtag, x.param_mode AS pmode, x.param_index AS pindex FROM symbol_extras x JOIN symbols s ON s.id = x.symbol_id ORDER BY s.qualified_name, x.param_index');
    // B1 noreturn
    for var Qn: string in ['uExtA1.Fail', 'uExtA1.TWorker.Stop'] do
    begin
      var R: TArray<Integer>:= RowsOf(X, 'qn', Qn);
      FRec.Add('B1-' + Qn, (Length(R) = 1) and (StrToIntDef(X.Cell(R[0], 'noreturn'), 0) = 1), 'directive ' + Qn + ': rows=' + IntToStr(Length(R)));
    end;
    var Ab: TArray<Integer>:= RowsOf(X, 'qn', 'System.SysUtils.Abort');
    FRec.Add('B1-Abort', (Length(Ab) = 1) and (StrToIntDef(X.Cell(Ab[0], 'noreturn'), 0) = 2), 'known System.SysUtils.Abort: rows=' + IntToStr(Length(Ab)));
    var Rl: TArray<Integer>:= RowsOf(X, 'qn', 'System.SysUtils.RaiseLastOSError');
    var Two: Integer:= 0;
    for var I: Integer in Rl do
      if StrToIntDef(X.Cell(I, 'noreturn'), 0) = 2 then
        Inc(Two);
    FRec.Add('B1-RaiseLast', (Length(Rl) = 2) and (Two = 2), 'both RaiseLastOSError overloads: rows=' + IntToStr(Length(Rl)));
    for var Qn: string in NoRow do
      FRec.Add('B1-no-' + Qn, Length(RowsOf(X, 'qn', Qn)) = 0, 'a row exists for ' + Qn);
    var Nr: Integer:= 0;
    for var I: Integer:= 0 to X.Count - 1 do
      if StrToIntDef(X.Cell(I, 'noreturn'), 0) <> 0 then
        Inc(Nr);
    FRec.Add('B1-total', Nr = 5, 'noreturn rows: ' + IntToStr(Nr));  // dl:ok magic-literal@c219 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    // B8 parameter mode
    for var K: Integer:= 0 to (Length(Modes) div 3) - 1 do  // dl:ok magic-literal@c787 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    begin
      var R: TArray<Integer>:= RowsOf(X, 'qn', Modes[K * 3]);
      var Got: string:= (if Length(R) = 1 then X.Cell(R[0], 'pmode') + '/' + X.Cell(R[0], 'pindex') else 'rows=' + IntToStr(Length(R)));
      FRec.Add('B8-' + Modes[K * 3], (Length(R) = 1) and (X.Cell(R[0], 'pmode') = Modes[K * 3 + 1]) and (StrToIntDef(X.Cell(R[0], 'pindex'), -1) = StrToInt(Modes[K * 3 + 2])), 'got=' + Got);
    end;
    var Np: TTwinRows:= TTwinKit.Sql(Fx, Fx.Db, 'SELECT COUNT(*) AS n FROM symbols WHERE kind = ''param''');
    var WithRow: Integer:= 0;
    for var I: Integer:= 0 to X.Count - 1 do
      if X.Cell(I, 'kind') = 'param' then
        Inc(WithRow);
    FRec.Add('B8-all', (Np.Count = 1) and (StrToIntDef(Np.Cell(0, 'n'), 0) > 0) and (StrToIntDef(Np.Cell(0, 'n'), 0) = WithRow), 'params=' + Np.Cell(0, 'n') + ' rows=' + IntToStr(WithRow));
    // B2 variant part
    for var K: Integer:= 0 to (Length(Variants) div 2) - 1 do
    begin
      var R: TArray<Integer>:= RowsOf(X, 'qn', Variants[K * 2]);
      FRec.Add('B2-' + Variants[K * 2], (Length(R) = 1) and (StrToIntDef(X.Cell(R[0], 'vpart'), -1) = StrToInt(Variants[K * 2 + 1])) and (StrToIntDef(X.Cell(R[0], 'vtag'), -1) = 0), 'rows=' + IntToStr(Length(R)));
    end;
    var Kd: TArray<Integer>:= RowsOf(X, 'qn', 'uExtA1.TShape.Kind');
    FRec.Add('B2-tag', (Length(Kd) = 1) and (X.Cell(Kd[0], 'kind') = 'field') and (StrToIntDef(X.Cell(Kd[0], 'vtag'), -1) = 1) and (StrToIntDef(X.Cell(Kd[0], 'vpart'), -1) = 0), 'tag Kind rows=' + IntToStr(Length(Kd)));
    var Tag: TTwinRows:= TTwinKit.Sql(Fx, Fx.Db, 'SELECT signature AS sig FROM symbols WHERE qualified_name = ''uExtA1.TShape.Kind'' AND kind = ''field''');
    FRec.Add('B2-tagsig', (Tag.Count = 1) and (Tag.Cell(0, 'sig') = 'TKind'), 'n=' + IntToStr(Tag.Count));
    FRec.Add('B2-no-Id', Length(RowsOf(X, 'qn', 'uExtA1.TShape.Id')) = 0, 'a row exists for TShape.Id');
    FRec.Add('B2-no-A', Length(RowsOf(X, 'qn', 'uExtA1.TPlain.A')) = 0, 'a row exists for TPlain.A');
    var Vr: Integer:= 0;
    for var I: Integer:= 0 to X.Count - 1 do
      if (StrToIntDef(X.Cell(I, 'vpart'), 0) <> 0) or (StrToIntDef(X.Cell(I, 'vtag'), 0) <> 0) then
        Inc(Vr);
    FRec.Add('B2-total', Vr = 6, 'variant rows: ' + IntToStr(Vr));  // dl:ok magic-literal@cd84 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    // C1 call literal arguments
    var C: TTwinRows:= TTwinKit.Sql(Fx, Fx.Db, 'SELECT a.callee_name AS callee, a.receiver_text AS recv, a.arg_index AS ai, a.arg_count AS ac, a.lit_kind AS lk, a.value AS val, a.call_line AS cl, a.lit_line AS ll, a.symbol_id AS sid, (SELECT COUNT(*) FROM refs r WHERE r.file_id = a.file_id AND r.start_line = a.call_line AND r.start_col = a.call_col AND r.kind IN (''call'', ''index-access'')) AS refs, (SELECT s.qualified_name FROM symbols s WHERE s.id = a.symbol_id) AS owner FROM call_literal_args a ORDER BY a.file_id, a.ordinal');
    var Sig: TArray<string>:= nil;
    for var I: Integer:= 0 to C.Count - 1 do
      Sig:= Sig + [C.Cell(I, 'callee') + '|' + C.Cell(I, 'recv') + '|' + C.Cell(I, 'ai') + '/' + C.Cell(I, 'ac') + '|' + C.Cell(I, 'lk') + '|' + C.Cell(I, 'val')];
    for var S: string in Sigs do
      FRec.Add('C1-' + S, TTwinKit.Has(Sig, S), 'row missing: ' + S);
    FRec.Add('C1-total', C.Count = Length(Sigs), 'n=' + IntToStr(C.Count) + ': ' + string.Join(' ; ', Sig));
    var BadRef: Integer:= 0;
    var BadOwner: Integer:= 0;
    for var I: Integer:= 0 to C.Count - 1 do
    begin
      if StrToIntDef(C.Cell(I, 'refs'), 0) <> 1 then
        Inc(BadRef);
      if C.Cell(I, 'owner') <> 'uExtA1.UseCalls' then
        Inc(BadOwner);
    end;
    FRec.Add('C1-refs', (C.Count > 0) and (BadRef = 0), 'rows that do not join exactly one call / index-access ref: ' + IntToStr(BadRef));
    FRec.Add('C1-owner', (C.Count > 0) and (BadOwner = 0), 'rows without the enclosing routine uExtA1.UseCalls: ' + IntToStr(BadOwner));
    var M: TArray<Integer>:= RowsOf(C, 'val', '-2');
    FRec.Add('C1-nextline', (Length(M) = 1) and (StrToIntDef(C.Cell(M[0], 'll'), -9) = StrToIntDef(C.Cell(M[0], 'cl'), 0) + 1), 'a literal on the next line does not keep its own lit_line');  // dl:ok magic-literal@0c45 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
  finally
    Fx.Free;
  end;
end;

procedure TDLT2j1ExtA1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2j1ExtA1Test.J1ExtA1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2j1ExtAttrTest.SetupFixture;  // dl:ok cyclomatic-complexity@1c09 -- REVIEWED 2026-12-03 DTEST2j: one linear fixture routine holding the runner checks one after the other, as the .ps1 does
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2jextattr');
  var Mk: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    var Src: string:= Fx.P('src');
    Fx.CopyFixture('tests\fixtures\v156-extattr', 'src');
    var L: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, 'uExtAttrUse.pas'));
    for var I: Integer:= 0 to High(L) do
    begin
      var H: TMatch:= TRegEx.Match(L[I], '\{ (M-[A-Z-]+) \}');
      if H.Success then
        Mk.AddOrSetValue(H.Groups[1].Value, I + 1);
    end;
    FRec.Add('markers', Mk.Count = 10, 'markers=' + IntToStr(Mk.Count));  // dl:ok magic-literal@e61b -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    var Db: string:= Fx.P('a.sqlite');
    FRec.Add('index', TTwinKit.Eng(Fx, ['index', Src, '--db', Db]).ExitCode = 0, 'index did not exit 0');
    var Refs: TTwinRows:= TTwinKit.Sql(Fx, Db, 'SELECT r.kind, r.name_text, r.start_line, r.start_col, r.end_col, s.name AS target, s.kind AS target_kind FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id WHERE f.path LIKE ''%uExtAttrUse.pas'' ORDER BY r.start_line, r.start_col LIMIT 100000');
    var Attr: TArray<Integer>:= RowsOf(Refs, 'kind', 'attribute');
    FRec.Add('control', Length(Attr) > 0, 'attribute refs=' + IntToStr(Length(Attr)) + ' all refs=' + IntToStr(Refs.Count));
    // the attribute refs on a marker's line
    var At: TFunc<string, TArray<Integer>>:=
      function(pMarker: string): TArray<Integer>
      begin
        Result:= nil;
        for var R: Integer in Attr do
          if StrToIntDef(Refs.Cell(R, 'start_line'), 0) = Mk[pMarker] then
            Result:= Result + [R];
      end;
    var One: TFunc<string, string, string, Boolean>:=
      function(pMarker, pName, pClass: string): Boolean
      begin
        var T: TArray<Integer>:= nil;
        for var R: Integer in At(pMarker) do
          if SameText(Refs.Cell(R, 'name_text'), pName) then
            T:= T + [R];
        Result:= (Length(T) = 1) and SameText(Refs.Cell(T[0], 'target'), pClass) and (Refs.Cell(T[0], 'target_kind') = 'class')
          and (StrToIntDef(Refs.Cell(T[0], 'end_col'), 0) - StrToIntDef(Refs.Cell(T[0], 'start_col'), 0) = Length(pName));
      end;
    var Shown: TFunc<string, string>:=
      function(pMarker: string): string
      begin
        Result:= '';
        for var R: Integer in At(pMarker) do
          Result:= Result + Refs.Cell(R, 'name_text') + '->' + Refs.Cell(R, 'target') + ', ';
      end;
    FRec.Add('A1-bare', One('M-BARE', 'Inject', 'InjectAttribute') and (Length(At('M-BARE')) = 1), Shown('M-BARE'));
    FRec.Add('A1-qual', One('M-QUAL', 'Inject', 'InjectAttribute') and (Length(At('M-QUAL')) = 1), Shown('M-QUAL'));
    FRec.Add('A1-args', One('M-ARGS', 'Named', 'NamedAttribute') and (Length(At('M-ARGS')) = 1), Shown('M-ARGS'));
    FRec.Add('A1-qual-args', One('M-QUAL-ARGS', 'Named', 'NamedAttribute') and (Length(At('M-QUAL-ARGS')) = 1), Shown('M-QUAL-ARGS'));
    FRec.Add('A1-list', One('M-LIST', 'WeakRef', 'WeakRefAttribute') and One('M-LIST', 'Tag', 'TagAttribute') and (Length(At('M-LIST')) = 2), Shown('M-LIST'));
    FRec.Add('A1-qual-list', One('M-QUAL-LIST', 'WeakRef', 'WeakRefAttribute') and One('M-QUAL-LIST', 'Named', 'NamedAttribute') and (Length(At('M-QUAL-LIST')) = 2), Shown('M-QUAL-LIST'));
    FRec.Add('A1-full', One('M-FULL', 'InjectAttribute', 'InjectAttribute') and (Length(At('M-FULL')) = 1), Shown('M-FULL'));
    FRec.Add('A1-qual-full', One('M-QUAL-FULL', 'InjectAttribute', 'InjectAttribute') and (Length(At('M-QUAL-FULL')) = 1), Shown('M-QUAL-FULL'));
    var Dotted: Integer:= 0;
    for var R: Integer in Attr do
      if Refs.Cell(R, 'name_text').Contains('.') then
        Inc(Dotted);
    FRec.Add('A1-eleven', (Length(Attr) = 11) and (Dotted = 0), 'refs=' + IntToStr(Length(Attr)) + ' dotted=' + IntToStr(Dotted));  // dl:ok magic-literal@12ab -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    // A2 arguments keep their refs
    var ArgOk: Integer:= 0;
    for var I: Integer:= 0 to Refs.Count - 1 do
      if (StrToIntDef(Refs.Cell(I, 'start_line'), 0) = Mk['M-QUAL-LIST']) and (Refs.Cell(I, 'kind') = 'member-access') and (Refs.Cell(I, 'name_text') = 'DefaultName') and (Refs.Cell(I, 'target') = 'DefaultName') then
        Inc(ArgOk);
    FRec.Add('A2-arg', ArgOk = 1, 'bound member-access DefaultName rows=' + IntToStr(ArgOk));
    var CallOnAttr: Integer:= 0;
    for var I: Integer:= 0 to Refs.Count - 1 do
      if Refs.Cell(I, 'kind') = 'call' then
        for var Pair: TPair<string, Integer> in Mk do
          if (Pair.Key <> 'M-CONTROL') and (Pair.Value = StrToIntDef(Refs.Cell(I, 'start_line'), 0)) then
            Inc(CallOnAttr);
    FRec.Add('A2-nocall', CallOnAttr = 0, 'call refs on attribute lines: ' + IntToStr(CallOnAttr));
    // A3 find-callers
    var Callers: TFunc<string, string>:=
      function(pName: string): string
      begin
        Result:= '';
        var Ls: TArray<Integer>:= nil;
        for var F: TTwinFind in TTwinKit.FindsOf(TTwinKit.Eng(Fx, ['query', 'find-callers', '--name', pName, '--db', Db, '--json']).StdOut) do
          if F.FileName.EndsWith('uExtAttrUse.pas') then
            Ls:= Ls + [F.Line];
        TArray.Sort<Integer>(Ls);
        for var N: Integer in Ls do
          Result:= Result + IntToStr(N) + ',';
      end;
    var Want: TFunc<TArray<string>, string>:=
      function(pM: TArray<string>): string
      begin
        var Ls: TArray<Integer>:= nil;
        for var S: string in pM do
          Ls:= Ls + [Mk[S]];
        TArray.Sort<Integer>(Ls);
        Result:= '';
        for var N: Integer in Ls do
          Result:= Result + IntToStr(N) + ',';
      end;
    FRec.Add('A3-InjectAttribute', Callers('InjectAttribute') = Want(['M-BARE', 'M-QUAL', 'M-FULL', 'M-QUAL-FULL']), 'got=' + Callers('InjectAttribute') + ' want=' + Want(['M-BARE', 'M-QUAL', 'M-FULL', 'M-QUAL-FULL']));
    FRec.Add('A3-Inject', Callers('Inject') = Want(['M-BARE', 'M-QUAL']), 'got=' + Callers('Inject') + ' want=' + Want(['M-BARE', 'M-QUAL']));
    FRec.Add('A3-NamedAttribute', Callers('NamedAttribute') = Want(['M-ARGS', 'M-QUAL-ARGS', 'M-QUAL-LIST']), 'got=' + Callers('NamedAttribute') + ' want=' + Want(['M-ARGS', 'M-QUAL-ARGS', 'M-QUAL-LIST']));
    // A4 negatives
    var Un: TArray<Integer>:= At('M-UNKNOWN');
    FRec.Add('A4-unknown', (Length(Un) = 1) and (Refs.Cell(Un[0], 'name_text') = 'NotIndexed') and (Refs.Cell(Un[0], 'target') = ''), Shown('M-UNKNOWN'));
    var Shape: string:= '';
    for var I: Integer:= 0 to Refs.Count - 1 do
      if StrToIntDef(Refs.Cell(I, 'start_line'), 0) = Mk['M-CONTROL'] then
        Shape:= Shape + (if Shape = '' then '' else ' ') + Refs.Cell(I, 'kind') + ':' + Refs.Cell(I, 'name_text');
    FRec.Add('A4-control', Shape = 'write:Result read:ExtAttr member-access:Common member-access:Attrs member-access:DefaultName', Shape);
    // A5 attributes table
    var Rows: TTwinRows:= TTwinKit.Sql(Fx, Db, 'SELECT a.attr_name, a.line FROM attributes a JOIN files f ON f.id = a.file_id WHERE f.path LIKE ''%uExtAttrUse.pas'' LIMIT 1000');
    FRec.Add('A5', Rows.Count = 11, 'rows=' + IntToStr(Rows.Count));  // dl:ok magic-literal@a484 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
  finally
    Mk.Free;
    Fx.Free;
  end;
end;

procedure TDLT2j1ExtAttrTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2j1ExtAttrTest.J1ExtAttrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= ['index', 'B1-uExtA1.Fail', 'B1-uExtA1.TWorker.Stop', 'B1-Abort', 'B1-RaiseLast'];
  for var Qn: string in NoRow do
    Ids:= Ids + ['B1-no-' + Qn];
  Ids:= Ids + ['B1-total'] + ModeCheckIds + ['B8-all'] + VariantCheckIds + ['B2-tag', 'B2-tagsig', 'B2-no-Id', 'B2-no-A', 'B2-total'] + SigCheckIds + ['C1-total', 'C1-refs', 'C1-owner', 'C1-nextline'];
  TC4Registry.Add('J1ExtA1Check', Ids);
  TC4Registry.Add('J1ExtAttrCheck', ['markers', 'index', 'control', 'A1-bare', 'A1-qual', 'A1-args', 'A1-qual-args', 'A1-list', 'A1-qual-list', 'A1-full', 'A1-qual-full', 'A1-eleven', 'A2-arg', 'A2-nocall', 'A3-InjectAttribute', 'A3-Inject', 'A3-NamedAttribute', 'A4-unknown', 'A4-control', 'A5']);
  TDUnitX.RegisterTestFixture(TDLT2j1ExtA1Test);
  TDUnitX.RegisterTestFixture(TDLT2j1ExtAttrTest);

end.
