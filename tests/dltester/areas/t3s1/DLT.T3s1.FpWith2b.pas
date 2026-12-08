unit DLT.T3s1.FpWith2b;

/// <summary>Twin of run_v162_fp_with2b.ps1: large-magic-number treats a row-helper call C(Tab, 'X', ftString, 40) and a FieldDefs.Add row as table rows, not quantities (with controls that still fire); unused-unit-in-uses reads the config key ide_required_units (a prefix list that REPLACES the default cx,dx).</summary>
/// <remarks>Same 16 checks as the runner (h1-h10, i1-i6 -> 16 tests). Fixtures: the runner's here-strings kept verbatim as tests\dltester\areas\t3s1\fixtures\fpwith2b_1.txt (uRow.pas) and fpwith2b_2.txt (uForm.pas). The engine is SPAWNED with --rules-dir pointing at the repo rules (the runner stages rules\ into its exe dir; the twin never writes an engine dir). Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_fp_with2b.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1FpWith2bTest = class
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
    procedure T1FpWith2bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

/// <summary>Whether a finding of the rule on uForm.pas names the unit.</summary>
function Hit(const pFound: TArray<TTwinFind>; const pUnit: string): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pFound do
    if (F.Rule = 'unused-unit-in-uses') and SameText(F.FileName, 'uForm.pas') and F.Msg.Contains(pUnit) then
      Exit(True);
end;

procedure TDLT3s1FpWith2bTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1fpwith2b');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    TT3.PutFix(Fx, 'fpwith2b_1.txt', 'uRow.pas');
    var N: TArray<Integer>:= TT3.LinesOf(TT3.Finds(Fx, ['lint', Fx.P('uRow.pas'), '--rule', 'large-magic-number', '--rules-dir', Rules]), 'large-magic-number');
    var S: string:= 'lines=' + TT3.Show(N);
    FRec.Add('h1 C(Tab, Name, ftString, 4000) silent', not TT3.Has(N, 11), S);  // dl:ok magic-literal@a7d6 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('h2 C(Tab, Note, ftString, 3000) silent', not TT3.Has(N, 12), S);  // dl:ok magic-literal@1409 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('h3 control: Pad(Buf, 4000) (no string arg) fires', TT3.Has(N, 13), S);  // dl:ok magic-literal@c27a -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('h4 control: X := Compute(5000) fires', TT3.Has(N, 14), S);  // dl:ok magic-literal@942d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('h5 control: if Check(7000) fires', TT3.Has(N, 15), S);  // dl:ok magic-literal@3c6d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('h6 control: Cache.Put(k, V, 86400) TTL fires', TT3.Has(N, 16), S);  // dl:ok magic-literal@c986 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('h7 control: Sock.Connect(host, 8080) fires', TT3.Has(N, 17), S);  // dl:ok large-magic-number@d126, magic-literal@d126 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('h8 control: Exec(sql, 3600) fires', TT3.Has(N, 18), S);  // dl:ok large-magic-number@172a, magic-literal@172a -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('h9 row after then: C(Tab, Code, ftString, 2000) silent', not TT3.Has(N, 19), S);  // dl:ok large-magic-number@f0a0, magic-literal@f0a0 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('h10 FieldDefs.Add(Memo, ftMemo, 9000) silent', not TT3.Has(N, 20), S);  // dl:ok magic-literal@c855 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check

    for var U: string in ['cxGraphics', 'tmsFoo', 'UtilsX'] do
      Fx.Put('i\' + U + '.pas', 'unit ' + U + ';'#10'interface'#10'type T' + U + '_Stub = class end;'#10'implementation'#10'end.'#10);
    Fx.Put('i\cxGrid.pas', 'unit cxGrid;'#10'interface'#10'type TcxGrid = class end;'#10'implementation'#10'end.'#10);
    TT3.PutFix(Fx, 'fpwith2b_2.txt', 'i\uForm.pas');
    Fx.Put('i\uForm.dfm', 'object Form1: TForm1'#10'  object cxGrid1: TcxGrid'#10'  end'#10'end'#10);
    var Db: string:= Fx.P('i.sqlite');
    TT3.Go(Fx, ['index', Fx.P('i'), '--db', Db]);
    Fx.Put('i-cfg.json', '{ "ide_required_units": ["tms"] }');
    var Def: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', 'unused-unit-in-uses', '--rules-dir', Rules]);
    var Cus: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', 'unused-unit-in-uses', '--config', Fx.P('i-cfg.json'), '--rules-dir', Rules]);
    FRec.Add('i1 default: cxGraphics silent (fixed cx/dx prefixes)', not Hit(Def, 'cxGraphics'));
    FRec.Add('i2 default control: tmsFoo fires', Hit(Def, 'tmsFoo'));
    FRec.Add('i3 default control: UtilsX fires', Hit(Def, 'UtilsX'));
    FRec.Add('i4 key ["tms"]: tmsFoo silent', not Hit(Cus, 'tmsFoo'));
    FRec.Add('i5 key ["tms"] replaces the default: cxGraphics fires', Hit(Cus, 'cxGraphics'));
    FRec.Add('i6 key ["tms"] control: UtilsX fires', Hit(Cus, 'UtilsX'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1FpWith2bTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1FpWith2bTest.T1FpWith2bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpWith2bCheck', ['h1 C(Tab, Name, ftString, 4000) silent', 'h2 C(Tab, Note, ftString, 3000) silent', 'h3 control: Pad(Buf, 4000) (no string arg) fires',
    'h4 control: X := Compute(5000) fires', 'h5 control: if Check(7000) fires', 'h6 control: Cache.Put(k, V, 86400) TTL fires', 'h7 control: Sock.Connect(host, 8080) fires',
    'h8 control: Exec(sql, 3600) fires', 'h9 row after then: C(Tab, Code, ftString, 2000) silent', 'h10 FieldDefs.Add(Memo, ftMemo, 9000) silent',
    'i1 default: cxGraphics silent (fixed cx/dx prefixes)', 'i2 default control: tmsFoo fires', 'i3 default control: UtilsX fires', 'i4 key ["tms"]: tmsFoo silent',
    'i5 key ["tms"] replaces the default: cxGraphics fires', 'i6 key ["tms"] control: UtilsX fires']);
  TDUnitX.RegisterTestFixture(TDLT3s1FpWith2bTest);

end.
