unit DLT.T2c4.Migrate;

/// <summary>`#migrate` of MEMBERS of a converted instance: a rename rewrites `btnTop.Click` / `Self.btnTop.Click` /
/// `btnTop.OnClick` (also after a CP1252 character on the same line), leaves an unconverted receiver and a `with` body
/// alone, is idempotent, and a book without #migrate changes nothing; a DL_NONE target wraps the access and fails the
/// compile on exactly the marked lines; the renamed unit compiles with dcc64.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_migrate.ps1 (30 checks -> 30 tests, same expectations; fixture folder
/// tests\autotest\fixtures\migrate copied to a scratch folder; the three compile checks spawn dcc64 through a generated
/// .bat). The runs happen once, in order, in the fixture set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_migrate.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4MigrateTest = class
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
    procedure MigrateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.T2a1;

const
  E9 = #$E9;
  CRLF = #13#10;

/// <summary>Reads a file with the ANSI code page 1252, as the runner does.</summary>
function Text1252(const pPath: string): string;
begin
  var Enc: TEncoding:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@19aa, magic-literal@19aa -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  try
    Result:= TFile.ReadAllText(pPath, Enc);
  finally
    Enc.Free;
  end;
end;

procedure TDLT2c4MigrateTest.SetupFixture;  // dl:ok cyclomatic-complexity@f1bf -- REVIEWED 2026-12-03 DTEST2c: SetupFixture runs the runner script once; its sequential Check list mirrors the ps1 1:1 and splitting it would break the run order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4migrate');
  try
    Fx.CopyFixture('tests\autotest\fixtures\migrate');
    // a CP1252 e-acute (one char, two UTF-8 bytes in the index) BEFORE a site on its line
    var MfText: string:= TFile.ReadAllText(Fx.P('MigForm.pas'), TEncoding.ASCII).Replace('XE9X', E9);
    var Ansi: TEncoding:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@73df, magic-literal@73df -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    try
      TFile.WriteAllBytes(Fx.P('MigForm.pas'), Ansi.GetBytes(MfText));
    finally
      Ansi.Free;
    end;
    Fx.Snapshot(['MigForm.dfm', 'DlForm.dfm']);
    Fx.Index;
    FRec.Add('V', TFile.Exists(Fx.Db));

    // ---- capability
    var R: TC4Res:= Fx.Run(['info', '--json']);
    FRec.Add('K1', (R.J <> nil) and C4IsTrue(R.J, 'capabilities.migrate_members'));

    // ---- rename: dry run JSON
    R:= Fx.Apply(Fx.P('MigForm.pas'), Fx.P('rename.rules'), ['--format', 'json']);
    var Ma: TArray<TJSONObject>:= C4Kinds(R.J, 'migrate-applied');
    FRec.Add('R1', (R.Code = 0) and (R.J <> nil), R.Out);
    var NotAcc: Integer:= 0;
    var Good: Integer:= 0;
    for var It: TJSONObject in Ma do
    begin
      if C4Str(It, 'field') <> 'access_sites' then
        Inc(NotAcc);
      if SameText(C4Str(It, 'instance'), 'btnTop') and ((SameText(C4Str(It, 'path'), 'Click') and SameText(C4Str(It, 'value'), 'Press')) or  // dl:ok boolean-expression-complexity@5262 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
        (SameText(C4Str(It, 'path'), 'OnClick') and SameText(C4Str(It, 'value'), 'OnPress'))) and (C4Int(It, 'rule_line') > 0) then
        Inc(Good);
    end;
    FRec.Add('R2', (Length(Ma) = 4) and (NotAcc = 0), R.Out);  // dl:ok magic-literal@8655 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    FRec.Add('R3', Good = 4, R.Out);  // dl:ok magic-literal@18a3 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    var Pu: Integer:= 0;
    var PuBad: Integer:= 0;
    for var It: TJSONObject in C4Objs(R.J, 'pas_uses') do
      if SameText(C4Str(It, 'instance'), 'btnTop') and (SameText(C4Str(It, 'member'), 'Click') or SameText(C4Str(It, 'member'), 'OnClick')) then
      begin
        Inc(Pu);
        if not SameText(C4Str(It, 'status'), 'mapped') then
          Inc(PuBad);
      end;
    FRec.Add('R4', (Pu = 2) and (PuBad = 0), R.Out);
    FRec.Add('R5', (Length(C4Kinds(R.J, 'migrate-check')) = 0) and (Length(C4Kinds(R.J, 'deliberate-break')) = 0), R.Out);

    // ---- rename: --apply
    R:= Fx.Apply(Fx.P('MigForm.pas'), Fx.P('rename.rules'), ['--apply', '--no-backup']);
    var T: string:= Text1252(Fx.P('MigForm.pas'));
    FRec.Add('R6', R.Code = 0, R.Out);
    FRec.Add('R7', T.Contains('  btnTop.Press;' + CRLF + '  Self.btnTop.Press;' + CRLF + '  btnTop.OnPress := DoClick;' + CRLF), T);
    FRec.Add('R8', T.Contains('Other.Caption := ''caf' + E9 + '''; btnTop.Press;' + CRLF), T);
    FRec.Add('R9', T.Contains('  Other.Click;' + CRLF), T);
    FRec.Add('R10', not C4Rx(T, 'btnTop\.(Click|OnClick)\b'), T);

    // ---- idempotence: restore the .dfm (the instance converts again), re-run
    Fx.RestoreOne('MigForm.dfm');
    Fx.Index;
    R:= Fx.Apply(Fx.P('MigForm.pas'), Fx.P('rename.rules'), ['--format', 'json']);
    FRec.Add('I1', Length(C4Kinds(R.J, 'migrate-applied')) = 0, R.Out);
    Fx.Apply(Fx.P('MigForm.pas'), Fx.P('rename.rules'), ['--apply', '--no-backup']);
    var T2: string:= Text1252(Fx.P('MigForm.pas'));
    FRec.Add('I2', (C4Cnt(T2, '\bPress\b') = 3) and (C4Cnt(T2, '\bOnPress\b') = 1), T2);  // dl:ok magic-literal@5a9d -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant

    // ---- positive control: the same code, a book with no #migrate
    R:= Fx.Apply(Fx.P('CtlForm.pas'), Fx.P('control.rules'), ['--format', 'json']);
    FRec.Add('C1', (R.Code = 0) and (Length(C4Kinds(R.J, 'migrate-applied')) + Length(C4Kinds(R.J, 'migrate-check')) + Length(C4Kinds(R.J, 'deliberate-break')) = 0), R.Out);
    R:= Fx.Apply(Fx.P('CtlForm.pas'), Fx.P('control.rules'), ['--apply', '--no-backup']);
    T:= Text1252(Fx.P('CtlForm.pas'));
    FRec.Add('C2', (R.Code = 0) and T.Contains('  btnTop.Click;' + CRLF + '  Self.btnTop.Click;' + CRLF + '  btnTop.OnClick := DoClick;' + CRLF), T);

    // ---- DL_NONE
    R:= Fx.Apply(Fx.P('DlForm.pas'), Fx.P('dlnone.rules'), ['--format', 'json']);
    var Db1: TArray<TJSONObject>:= C4Kinds(R.J, 'deliberate-break');
    var Odd: Integer:= 0;
    var Paths: TStringList:= TStringList.Create;
    try
      Paths.Sorted:= True;
      Paths.Duplicates:= dupAccept;
      var OldOk: Integer:= 0;
      for var It: TJSONObject in Db1 do
      begin
        if (C4Str(It, 'field') <> 'todos') or (C4Str(It, 'value') <> 'DL_NONE') then
          Inc(Odd);
        Paths.Add(C4Str(It, 'path'));
        if SameText(C4Str(It, 'old_value'), 'btnTop.' + C4Str(It, 'path')) then
          Inc(OldOk);
      end;
      FRec.Add('D1', (Length(Db1) = 2) and (Odd = 0) and (Paths.CommaText = 'Count,Hint'), R.Out);
      FRec.Add('D2', OldOk = 2, R.Out);
    finally
      Paths.Free;
    end;
    Pu:= 0;
    PuBad:= 0;  // dl:ok duplicate-code@dbf7 -- REVIEWED 2026-12-03 DTEST2c: twin fixtures repeat the runner fixture shape on purpose, each twin stays independent of its siblings
    for var It: TJSONObject in C4Objs(R.J, 'pas_uses') do
      if SameText(C4Str(It, 'instance'), 'btnTop') and (SameText(C4Str(It, 'member'), 'Count') or SameText(C4Str(It, 'member'), 'Hint')) then
      begin
        Inc(Pu);
        if not SameText(C4Str(It, 'status'), 'mapped') then
          Inc(PuBad);
      end;
    FRec.Add('D3', (Pu = 2) and (PuBad = 0), R.Out);
    R:= Fx.Apply(Fx.P('DlForm.pas'), Fx.P('dlnone.rules'), ['--apply', '--no-backup']);
    T:= Text1252(Fx.P('DlForm.pas'));
    FRec.Add('D4', (R.Code = 0) and T.Contains('  btnTop.Press;' + CRLF + '  N := DL_NONE(btnTop.Count);' + CRLF + '  DL_NONE(btnTop.Hint) := ''h'';' + CRLF), T);
    Fx.RestoreOne('DlForm.dfm');
    Fx.Index;
    R:= Fx.Apply(Fx.P('DlForm.pas'), Fx.P('dlnone.rules'), ['--format', 'json']);
    var Db2: TArray<TJSONObject>:= C4Kinds(R.J, 'deliberate-break');
    var Marked: Integer:= 0;
    for var It: TJSONObject in Db2 do
      if C4Rx(C4Str(It, 'text'), 'already DL_NONE-marked') then
        Inc(Marked);
    FRec.Add('I4', (Length(Db2) = 2) and (Marked = 2), R.Out);
    Fx.Apply(Fx.P('DlForm.pas'), Fx.P('dlnone.rules'), ['--apply', '--no-backup']);
    T2:= Text1252(Fx.P('DlForm.pas'));
    FRec.Add('I3', (not T2.Contains('DL_NONE(DL_NONE(')) and (C4Cnt(T2, 'DL_NONE\(') = 2), T2);

    // ---- with block
    R:= Fx.Apply(Fx.P('WithForm.pas'), Fx.P('rename.rules'), ['--format', 'json']);
    var Mc: TArray<TJSONObject>:= C4Kinds(R.J, 'migrate-check');
    var WithLine: Integer:= 0;
    var WLines: TArray<string>:= Text1252(Fx.P('WithForm.pas')).Replace(CRLF, #10).Split([#10]);
    for var I: Integer:= 0 to High(WLines) do
      if WLines[I] = '  with btnTop do' then
      begin
        WithLine:= I + 1;
        Break;
      end;
    var W1: Integer:= 0;
    var Mtxt: string:= '';
    for var It: TJSONObject in Mc do
    begin
      Mtxt:= Mtxt + C4Str(It, 'line') + ': ' + C4Str(It, 'text') + ' | ';
      if (C4Int(It, 'line') = WithLine) and (C4Str(It, 'field') = 'warnings') and SameText(C4Str(It, 'instance'), 'btnTop') then
        Inc(W1);
    end;
    FRec.Add('W1', (WithLine > 0) and (W1 >= 1), Mtxt);
    FRec.Add('W2', Length(C4Kinds(R.J, 'migrate-applied')) = 1, R.Out);
    R:= Fx.Apply(Fx.P('WithForm.pas'), Fx.P('rename.rules'), ['--apply', '--no-backup']);
    T:= Text1252(Fx.P('WithForm.pas'));
    FRec.Add('W3', (R.Code = 0) and T.Contains('  with btnTop do' + CRLF + '    Click;' + CRLF + '  btnTop.Press;' + CRLF), T);

    // ---- compile: rename compiles; DL_NONE fails on exactly its lines
    var Cl: string:= Fx.Compile('PR', ['MigForm']);
    var Err: Integer:= 0;
    var ErrTxt: string:= '';
    for var L: string in Cl.Replace(#13#10, #10).Split([#10]) do
      if C4Rx(L, 'Error|Fatal') then
      begin
        Inc(Err);
        ErrTxt:= ErrTxt + L + ' | ';
      end;
    FRec.Add('J1', Cl.Contains('BUILD_EXITCODE=0') and (Err = 0), ErrTxt);
    Cl:= Fx.Compile('PD', ['DlForm']);
    var DlLines: string:= '';
    var DlCount: Integer:= 0;
    var N: Integer:= 0;
    for var Ln: string in Text1252(Fx.P('DlForm.pas')).Replace(CRLF, #10).Split([#10]) do
    begin
      Inc(N);
      if Ln.Contains('DL_NONE(') then
      begin
        DlLines:= DlLines + (if DlLines = '' then '' else ',') + IntToStr(N);
        Inc(DlCount);
      end;
    end;
    var ErrAt: TList<Integer>:= TList<Integer>.Create;
    try
      for var M: TMatch in TRegEx.Matches(Cl, '(?m)DlForm\.pas\((\d+)\)\s*(?:Error|error)') do
        if not ErrAt.Contains(StrToInt(M.Groups[1].Value)) then
          ErrAt.Add(StrToInt(M.Groups[1].Value));
      ErrAt.Sort;
      var ErrJoined: string:= '';
      for var E: Integer in ErrAt do
        ErrJoined:= ErrJoined + (if ErrJoined = '' then '' else ',') + IntToStr(E);
      FRec.Add('J2', not Cl.Contains('BUILD_EXITCODE=0'), Cl);
      FRec.Add('J3', (ErrJoined = DlLines) and (DlCount = 2) and C4Rx(Cl, 'DL_NONE'), 'errors at [' + ErrJoined + '], markers at [' + DlLines + ']');
    finally
      ErrAt.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4MigrateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4MigrateTest.MigrateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('MigrateCheck', ['V', 'K1', 'R1', 'R2', 'R3', 'R4', 'R5', 'R6', 'R7', 'R8', 'R9', 'R10', 'I1', 'I2', 'C1', 'C2',
    'D1', 'D2', 'D3', 'D4', 'I4', 'I3', 'W1', 'W2', 'W3', 'J1', 'J2', 'J3']);
  TDUnitX.RegisterTestFixture(TDLT2c4MigrateTest);

end.