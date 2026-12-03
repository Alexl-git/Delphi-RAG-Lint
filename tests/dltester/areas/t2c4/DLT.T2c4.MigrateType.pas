unit DLT.T2c4.MigrateType;

/// <summary>`#migrate Old -> New[, Unit]` renames a TYPE / identifier in the .pas code (file scope or inside a #convert
/// block), maps enum members by name (never by ordinal, explicit lines win), warns instead of renaming for an unmatched
/// member, an unresolvable target or a qualified name, adds the target's unit (interface or implementation uses), works with
/// no instance to convert, is idempotent, and the applied units compile with dcc64.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_migrate_type.ps1 (40 checks -> 40 tests, same expectations; fixture
/// folder tests\autotest\fixtures\migrate_type copied to a scratch folder; J1 spawns dcc64). The runs happen once, in order,
/// in the fixture set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_migrate_type.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4MigrateTypeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Copies and indexes the fixture and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure MigrateTypeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.NetEncoding,
  DLT.T2a1;

const
  CRLF = #13#10;
  WANT_USE = 'scoBusy=1,scoDefault=2,scoWait=1,TGoneOld=1,TOldThing=3,TScreenCursorOld=9';
  WANT_CODE = 'scoDefault=1,scoWait=1,TScreenCursorOld=1';

/// <summary>Counts items with a given path and value (case-insensitive, as -eq).</summary>
function Cnt(const pItems: TArray<TJSONObject>; const pPath, pValue: string): Integer;
begin
  Result:= 0;
  for var It: TJSONObject in pItems do
    if SameText(C4Str(It, 'path'), pPath) and SameText(C4Str(It, 'value'), pValue) then
      Inc(Result);
end;

/// <summary>Items rendered path-&gt;value for a failure message.</summary>
function Arrow(const pItems: TArray<TJSONObject>): string;
begin
  Result:= '';
  for var It: TJSONObject in pItems do
    Result:= Result + (if Result = '' then '' else ', ') + C4Str(It, 'path') + '->' + C4Str(It, 'value');
end;

/// <summary>Items rendered path@line: text for a failure message.</summary>
function Chk(const pItems: TArray<TJSONObject>): string;
begin
  Result:= '';
  for var It: TJSONObject in pItems do
    Result:= Result + (if Result = '' then '' else ' | ') + C4Str(It, 'path') + '@' + C4Str(It, 'line') + ': ' + C4Str(It, 'text');
end;

procedure TDLT2c4MigrateTypeTest.SetupFixture;  // dl:ok cognitive-complexity@8a52, cyclomatic-complexity@8a52 -- REVIEWED 2026-12-03 DTEST2c: SetupFixture runs the runner script once; its sequential Check list mirrors the ps1 1:1 and splitting it would break the run order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4migtype');
  try
    Fx.CopyFixture('tests\autotest\fixtures\migrate_type');
    Fx.Snapshot(['CvUse.pas', 'CvUse.dfm', 'CvWarn.pas', 'CvWarn.dfm', 'CvImpl.pas', 'CvImpl.dfm', 'CvCode.pas', 'CvNoInst.pas', 'CvNoInst.dfm']);
    Fx.Index;
    FRec.Add('V', TFile.Exists(Fx.Db));
    var Rules: string;
    var R: TC4Res:= Fx.Apply(Fx.P('CvUse.pas'), Fx.P('type.rules'), ['--format', 'json']);
    var Ma: TArray<TJSONObject>:= C4Kinds(R.J, 'migrate-applied');

    // ---- dry run: file-scope book
    FRec.Add('T1', (R.Code = 0) and (R.J <> nil), R.Out);
    FRec.Add('T2', C4Tally(Ma) = WANT_USE, C4Tally(Ma));
    FRec.Add('T3', (Cnt(Ma, 'scoBusy', 'scnHourGlass') = 1) and (Cnt(Ma, '', 'scnBusy') = 0), Arrow(Ma));
    var NWait: Integer:= 0;
    for var It: TJSONObject in Ma do
      if (SameText(C4Str(It, 'path'), 'scoWait') and SameText(C4Str(It, 'value'), 'scnWait')) or
        (SameText(C4Str(It, 'path'), 'scoDefault') and SameText(C4Str(It, 'value'), 'scnDefault')) then
        Inc(NWait);
    FRec.Add('T4', NWait = 3, Arrow(Ma));  // dl:ok magic-literal@4492 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    var BadLine: Integer:= 0;
    for var It: TJSONObject in Ma do
      if (C4Int(It, 'line') <= 0) or (C4Int(It, 'rule_line') <= 0) then
        Inc(BadLine);
    FRec.Add('T5', (BadLine = 0) and (Length(Ma) > 0), R.Out);
    FRec.Add('T6', Length(C4Kinds(R.J, 'migrate-check')) = 0, Chk(C4Kinds(R.J, 'migrate-check')));
    var Plan: string:= C4Tally(Ma);

    // ---- the same rules inside the #convert block
    R:= Fx.Apply(Fx.P('CvUse.pas'), Fx.P('inblock.rules'), ['--format', 'json']);
    var Mb: TArray<TJSONObject>:= C4Kinds(R.J, 'migrate-applied');
    FRec.Add('B1', C4Tally(Mb) = Plan, C4Tally(Mb));
    FRec.Add('B2', Length(C4Kinds(R.J, 'migrate-check')) = 0, Chk(C4Kinds(R.J, 'migrate-check')));

    // ---- positive control
    R:= Fx.Apply(Fx.P('CvUse.pas'), Fx.P('control.rules'), ['--format', 'json']);
    FRec.Add('C1', (R.Code = 0) and (Length(C4Kinds(R.J, 'migrate-applied')) + Length(C4Kinds(R.J, 'migrate-check')) = 0), R.Out);
    R:= Fx.Apply(Fx.P('CvUse.pas'), Fx.P('control.rules'), ['--apply', '--no-backup']);
    var T: string:= Fx.Text('CvUse.pas');
    FRec.Add('C2', (R.Code = 0) and (C4Cnt(T, '\bTScreenCursorOld\b') = 10) and T.Contains('  C:= scoWait;') and T.Contains('O is TOldThing'), T);  // dl:ok magic-literal@7d26 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    Fx.Restore;
    Fx.Index;

    // ---- apply
    R:= Fx.Apply(Fx.P('CvUse.pas'), Fx.P('type.rules'), ['--apply', '--no-backup']);
    T:= Fx.Text('CvUse.pas');
    FRec.Add('A1', R.Code = 0, R.Out);
    FRec.Add('A2', T.Contains('    FCur: TScreenCursorNew;') and T.Contains('    function Cur(P: TScreenCursorNew): TScreenCursorNew;') and  // dl:ok boolean-expression-complexity@49c3 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      T.Contains('function TCvUse.Cur(P: TScreenCursorNew): TScreenCursorNew;') and T.Contains('  C: TScreenCursorNew;') and
      T.Contains('  L: TList<TScreenCursorNew>;') and T.Contains('C:= TScreenCursorNew(1);') and T.Contains('L:= TList<TScreenCursorNew>.Create;'), T);
    FRec.Add('A3', T.Contains('  C:= scnWait;') and T.Contains('if P = scnDefault then') and T.Contains('if P = scnHourGlass then C:= scnDefault;'), T);
    FRec.Add('A4', T.Contains('if O is TNewThing then Result:= (O as TNewThing).Tag + TNewThing(O).Tag') and T.Contains('  G: TNewThing;'), T);
    FRec.Add('A5', T.Contains('{ TScreenCursorOld in a comment stays }') and T.Contains('S:= ''scoWait'';') and T.Contains('// scoWait in a line comment stays'), T);
    FRec.Add('A6', (C4Cnt(T, '\bTScreenCursorOld\b') = 1) and not C4Rx(T, '\bTOldThing\b|\bTGoneOld\b'), T);
    FRec.Add('A7', C4Rx(T, '(?s)interface\s+uses[^;]*\bCvNew\b[^;]*;.*implementation'), T);
    FRec.Add('A8', T.Contains('    F: TNewField;'), T);

    // ---- uses placement: unit absent from uses, usage only in the implementation section
    var Ib: TBytes:= Fx.Orig('CvImpl.pas');
    Fx.Apply(Fx.P('CvImpl.pas'), Fx.P('type.rules'), []);
    FRec.Add('U1', C4SameBytes(Fx.Bytes('CvImpl.pas'), Ib) and not C4Rx(Fx.Text('CvImpl.pas'), 'CvNew'), Fx.Text('CvImpl.pas'));
    R:= Fx.Apply(Fx.P('CvImpl.pas'), Fx.P('type.rules'), ['--apply', '--no-backup']);
    T:= Fx.Text('CvImpl.pas');
    FRec.Add('U2', (R.Code = 0) and T.Contains('  C: TScreenCursorNew;') and T.Contains('C:= scnWait;'), R.Out);
    FRec.Add('U3', C4Cnt(T, '\bCvNew\b') = 1, T);
    FRec.Add('U4', C4Rx(T, '(?s)implementation\s+uses[^;]*\bCvNew\b[^;]*;') and not C4Rx(T, '(?s)interface\s+uses[^;]*\bCvNew\b[^;]*;.*implementation'), T);
    Fx.RestoreOne('CvImpl.dfm');
    Fx.Index;
    R:= Fx.Apply(Fx.P('CvImpl.pas'), Fx.P('type.rules'), ['--apply', '--no-backup']);
    var T2: string:= Fx.Text('CvImpl.pas');
    FRec.Add('U5', (R.Code = 0) and (T2 = T) and (C4Cnt(T2, '\bCvNew\b') = 1), 'code=' + IntToStr(R.Code) + ' ' + R.Out);
    // ---- idempotence
    Fx.RestoreOne('CvUse.dfm');
    Fx.Index;
    R:= Fx.Apply(Fx.P('CvUse.pas'), Fx.P('type.rules'), ['--format', 'json']);
    FRec.Add('I1', (R.Code = 0) and (Length(C4Kinds(R.J, 'migrate-applied')) = 0), R.Out);

    // ---- warnings: unmatched member, unresolvable target, qualified
    R:= Fx.Apply(Fx.P('CvWarn.pas'), Fx.P('type.rules'), ['--format', 'json']);
    var Mc: TArray<TJSONObject>:= C4Kinds(R.J, 'migrate-check');
    var Wl: TArray<string>:= Fx.Text('CvWarn.pas').Replace(CRLF, #10).Split([#10]);
    var LineOf: TFunc<string, Integer>:=
      function(pS: string): Integer
      begin
        Result:= 0;
        for var I: Integer:= 0 to High(Wl) do
          if SameText(Wl[I], pS) then
            Exit(I + 1);
      end;
    FRec.Add('W1', (R.Code = 0) and (R.J <> nil), R.Out);
    var N2, N3, N3b, N4: Integer;
    N2:= 0;
    N3:= 0;
    N3b:= 0;
    N4:= 0;
    for var It: TJSONObject in Mc do
    begin
      if SameText(C4Str(It, 'path'), 'scoOther') and (C4Int(It, 'line') = LineOf('  C:= scoOther;')) and (C4Str(It, 'field') = 'warnings') then
        Inc(N2);
      if SameText(C4Str(It, 'path'), 'TOldThing2') and (C4Int(It, 'line') = LineOf('  T: TOldThing2;')) and C4Rx(C4Str(It, 'text'), 'TNoSuchType') then
        Inc(N3);
      if (C4Int(It, 'line') = 0) and (C4Int(It, 'rule_line') = 5) and SameText(C4Str(It, 'path'), 'TOldThing2') and  // dl:ok magic-literal@fc4d -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
        C4Rx(C4Str(It, 'text'), 'the target TNoSuchType resolves in no supplied index') then
        Inc(N3b);
      if SameText(C4Str(It, 'path'), 'scoWait') and (C4Int(It, 'line') = LineOf('  C:= CvLib.scoWait;')) then
        Inc(N4);
    end;
    FRec.Add('W2', N2 = 1, Chk(Mc));
    FRec.Add('W3', N3 = 1, Chk(Mc));
    FRec.Add('W3b', N3b = 1, Chk(Mc));
    FRec.Add('W4', N4 = 1, Chk(Mc));
    FRec.Add('W5', C4Tally(C4Kinds(R.J, 'migrate-applied')) = 'TScreenCursorOld=1', C4Tally(C4Kinds(R.J, 'migrate-applied')));
    R:= Fx.Apply(Fx.P('CvWarn.pas'), Fx.P('type.rules'), ['--apply', '--no-backup']);
    T:= Fx.Text('CvWarn.pas');
    FRec.Add('W6', (R.Code = 0) and T.Contains('  C:= scoOther;') and T.Contains('  T: TOldThing2;') and T.Contains('  C:= CvLib.scoWait;') and T.Contains('  C: TScreenCursorNew;'), T);

    // ---- no instance needed: no .dfm / no matching instance (1.42 MIG-TYPE)
    R:= Fx.Apply(Fx.P('CvCode.pas'), Fx.P('type.rules'), ['--format', 'json']);
    FRec.Add('N1', (R.Code = 0) and (R.J <> nil) and C4IsTrue(R.J, 'ok') and (TT2a1.PathStr(R.J, 'component_part') = 'skipped-no-dfm') and
      (C4Tally(C4Kinds(R.J, 'migrate-applied')) = WANT_CODE), R.Out);
    R:= Fx.Apply(Fx.P('CvCode.pas'), Fx.P('type.rules'), ['--apply', '--no-backup']);
    T:= Fx.Text('CvCode.pas');
    FRec.Add('N2', (R.Code = 0) and T.Contains('  C: TScreenCursorNew;') and T.Contains('  C:= scnWait;') and T.Contains('  if C = scnDefault then Exit;') and  // dl:ok boolean-expression-complexity@7e24 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      (C4Cnt(T, '\bCvNew\b') = 1) and C4Rx(T, '(?s)implementation\s+uses[^;]*\bCvNew\b[^;]*;') and not TFile.Exists(Fx.P('CvCode.dfm')), R.Out + #10 + T);
    var Nb: TBytes:= Fx.Bytes('CvNoInst.dfm');
    R:= Fx.Apply(Fx.P('CvNoInst.pas'), Fx.P('type.rules'), ['--format', 'json']);
    FRec.Add('N3', (R.Code = 0) and (R.J <> nil) and C4IsTrue(R.J, 'ok') and (TT2a1.PathStr(R.J, 'component_part') = 'applied') and
      (C4Tally(C4Kinds(R.J, 'migrate-applied')) = WANT_CODE), R.Out);
    R:= Fx.Apply(Fx.P('CvNoInst.pas'), Fx.P('type.rules'), ['--apply', '--no-backup']);
    T:= Fx.Text('CvNoInst.pas');
    FRec.Add('N4', (R.Code = 0) and T.Contains('  C: TScreenCursorNew;') and T.Contains('  C:= scnWait;') and (C4Cnt(T, '\bCvNew\b') = 1) and
      C4SameBytes(Fx.Bytes('CvNoInst.dfm'), Nb), R.Out + #10 + T);
    Fx.RestoreOne('CvCode.pas');
    Fx.Index;
    R:= Fx.Apply(Fx.P('CvCode.pas'), Fx.P('unitmig.rules'), ['--apply', '--no-backup']);
    T:= Fx.Text('CvCode.pas');
    FRec.Add('N5', (R.Code = 0) and T.Contains('  C: TScreenCursorNew;') and T.Contains('  C:= scnWait;') and (C4Cnt(T, '\bCvNew\b') = 1) and
      (C4Cnt(T, '\bSystem\.Types\b') = 1), R.Out + #10 + T);
    R:= Fx.Apply(Fx.P('CvPlain.pas'), Fx.P('type.rules'), []);
    FRec.Add('N6', (R.Code = 1) and C4Rx(R.Out, 'sibling \.dfm not found'), R.Out);
    R:= Fx.Apply(Fx.P('CvPlainInst.pas'), Fx.P('type.rules'), ['--format', 'json']);
    FRec.Add('N7', (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'false') and C4Rx(TT2a1.PathStr(R.J, 'error'), 'no convertible instances found'), R.Out);

    // ---- compile the applied clean unit
    var Cl: string:= Fx.Compile('PT', ['CvLib', 'CvNew', 'CvUse', 'CvCode', 'CvNoInst']);
    var ErrN: Integer:= 0;
    var ErrTxt: string:= '';
    for var L: string in Cl.Replace(CRLF, #10).Split([#10]) do
      if C4Rx(L, 'Error|Fatal') then
      begin
        Inc(ErrN);
        ErrTxt:= ErrTxt + L + ' | ';
      end;
    FRec.Add('J1', Cl.Contains('BUILD_EXITCODE=0') and (ErrN = 0), ErrTxt);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4MigrateTypeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4MigrateTypeTest.MigrateTypeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('MigrateTypeCheck', ['V', 'T1', 'T2', 'T3', 'T4', 'T5', 'T6', 'B1', 'B2', 'C1', 'C2', 'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7', 'A8',
    'U1', 'U2', 'U3', 'U4', 'U5', 'I1', 'W1', 'W2', 'W3', 'W3b', 'W4', 'W5', 'W6', 'N1', 'N2', 'N3', 'N4', 'N5', 'N6', 'N7', 'J1']);
  TDUnitX.RegisterTestFixture(TDLT2c4MigrateTypeTest);

end.