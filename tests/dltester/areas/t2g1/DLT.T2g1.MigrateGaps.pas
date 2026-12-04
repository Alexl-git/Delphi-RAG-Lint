unit DLT.T2g1.MigrateGaps;

/// <summary>CONVERTER #migrate slice 1 output gaps, engine side: G8 a `#migrate X -> DL_NONE` break is a marker and never an unresolved
/// unit; G9 migrate items carry the from_type / to_type of their #convert block; G11 migrate-check items carry old_value; G4 pas_uses
/// rows carry migrate_to; G7 every pas_uses row carries rules_file; G10 a member reached through `with btnTop do` joins lines[];
/// G3 convert-validate warns on a #migrate convert-apply refuses.</summary>
/// <remarks>Twin of tests\autotest\run_migrate_gaps.ps1, complete (one test per Check of the runner, positive controls included).
/// The fixture units are tests\autotest\fixtures\migrate, copied to a scratch folder and indexed there. Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_migrate_gaps.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1MigrateGapsTest = class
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
    procedure G1MigrateGapsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  DLT.Engine,
  DLT.T2g1.Common;

/// <summary>The migrate-kind items of a result.</summary>
function MigItems(pJ: TJSONValue): TArray<TJSONObject>;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pJ, 'items') do
    if MatchText(C4Str(O, 'kind'), ['migrate-applied', 'deliberate-break', 'migrate-check']) then
      Result:= Result + [O];
end;

/// <summary>The pas_uses rows of instance btnTop and one member.</summary>
function Row(pJ: TJSONValue; const pMember: string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pJ, 'pas_uses') do
    if SameText(C4Str(O, 'instance'), 'btnTop') and SameText(C4Str(O, 'member'), pMember) then
      Result:= Result + [O];
end;

/// <summary>Tells whether an item has a key at all.</summary>
function HasKey(pO: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pO <> nil) and (pO.FindValue(pKey) <> nil);
end;

/// <summary>Joined texts for assertion messages.</summary>
function Brief(pJ: TJSONAncestor): string;
begin
  Result:= (if pJ = nil then '<no json>' else pJ.ToString);
end;

procedure TDLT2g1MigrateGapsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1migrategaps');
  try
    Fx.CopyFixture('tests\autotest\fixtures\migrate');
    Fx.Index;
    FRec.Add('V', TFile.Exists(Fx.Db), 'the fixture index was not built');
    var D: TC4Res:= Fx.Apply(Fx.P('DlForm.pas'), Fx.P('dlnone.rules'), ['--format', 'json']);
    FRec.Add('G8-0', (D.Code = 0) and (D.J <> nil), 'exit=' + IntToStr(D.Code) + ' ' + D.Out);
    FRec.Add('G8-1', Length(C4Kinds(D.J, 'deliberate-break')) = 2, 'deliberate-break items: ' + IntToStr(Length(C4Kinds(D.J, 'deliberate-break'))));
    var Unres: Integer:= 0;
    for var O: TJSONObject in C4Kinds(D.J, 'uses-unit-unresolved') do
      if C4Rx(C4Str(O, 'text'), 'DL_NONE') then
        Inc(Unres);
    FRec.Add('G8-2', Unres = 0, 'uses-unit-unresolved items name DL_NONE: ' + IntToStr(Unres));
    var N: Integer:= 0;
    for var O: TJSONObject in C4Objs(D.J, 'uses_unresolved') do
      if SameText(C4Str(O, 'name'), 'DL_NONE') then
        Inc(N);
    FRec.Add('G8-3', N = 0, 'uses_unresolved rows named DL_NONE: ' + IntToStr(N));
    N:= 0;
    for var W: string in C4Strs(D.J, 'warnings') do
      if C4Rx(W, 'DL_NONE') then
        Inc(N);
    FRec.Add('G8-4', N = 0, 'warnings naming DL_NONE: ' + IntToStr(N));

    var M: TC4Res:= Fx.Apply(Fx.P('MigForm.pas'), Fx.P('rename.rules'), ['--format', 'json']);
    var W: TC4Res:= Fx.Apply(Fx.P('WithForm.pas'), Fx.P('rename.rules'), ['--format', 'json']);
    var All: TArray<TJSONObject>:= MigItems(D.J) + MigItems(M.J) + MigItems(W.J);
    var Missing: string:= '';
    for var K: string in ['migrate-applied', 'deliberate-break', 'migrate-check'] do
    begin
      var Seen: Boolean:= False;
      for var O: TJSONObject in All do
        Seen:= Seen or SameText(C4Str(O, 'kind'), K);
      if not Seen then
        Missing:= Missing + ' ' + K;
    end;
    FRec.Add('G9-0', Missing = '', 'no item of kind:' + Missing);
    var Bad: string:= '';
    for var O: TJSONObject in All do
      if (C4Str(O, 'from_type') <> 'TSrcBtn') or (C4Str(O, 'to_type') <> 'TDstBtn') then
        Bad:= Bad + Format('%s@%s=[%s->%s] ', [C4Str(O, 'kind'), C4Str(O, 'line'), C4Str(O, 'from_type'), C4Str(O, 'to_type')]);  // dl:ok concat-in-loop@f5af -- REVIEWED 2026-12-03 DTEST2g: tiny test-side message / hex text, a handful of iterations
    FRec.Add('G9-1', Bad = '', 'items without TSrcBtn -> TDstBtn: ' + Bad);
    var McCount: Integer:= 0;
    var McBad: Integer:= 0;
    for var O: TJSONObject in All do
      if SameText(C4Str(O, 'kind'), 'migrate-check') then
      begin
        Inc(McCount);
        if not HasKey(O, 'old_value') or (C4Str(O, 'old_value') <> C4Str(O, 'path')) then
          Inc(McBad);
      end;
    FRec.Add('G11', (McCount > 0) and (McBad = 0), Format('migrate-check items=%d without old_value=path: %d', [McCount, McBad]));

    var Cnt: TArray<TJSONObject>:= Row(D.J, 'Count');
    var Hint: TArray<TJSONObject>:= Row(D.J, 'Hint');
    var Clk: TArray<TJSONObject>:= Row(D.J, 'Click');
    var Cap: TArray<TJSONObject>:= Row(D.J, 'Caption');
    FRec.Add('G4-1', (Length(Cnt) = 1) and (Length(Hint) = 1) and (C4Str(Cnt[0], 'migrate_to') = 'DL_NONE') and (C4Str(Hint[0], 'migrate_to') = 'DL_NONE') and  // dl:ok boolean-expression-complexity@d4c2 -- REVIEWED 2026-12-03 DTEST2g: one conjunction mirrors the runner check it twins
      (C4Str(Cnt[0], 'status') = 'mapped') and (C4Str(Hint[0], 'status') = 'mapped'), 'Count/Hint rows: ' + Brief(D.J));
    FRec.Add('G4-2', (Length(Clk) = 1) and (C4Str(Clk[0], 'migrate_to') = 'Press'), 'Click rows: ' + IntToStr(Length(Clk)));
    FRec.Add('G4-3', (Length(Cap) = 1) and HasKey(Cap[0], 'migrate_to') and (C4Str(Cap[0], 'migrate_to') = ''), 'Caption rows: ' + IntToStr(Length(Cap)));

    var RulesOk: Boolean:= (C4Len(D.J, 'pas_uses') + C4Len(M.J, 'pas_uses') > 0) and (C4Str(D.J, 'rules_file') <> '');
    for var O: TJSONObject in C4Objs(D.J, 'pas_uses') do
      RulesOk:= RulesOk and (C4Str(O, 'rules_file') = C4Str(D.J, 'rules_file'));
    for var O: TJSONObject in C4Objs(M.J, 'pas_uses') do
      RulesOk:= RulesOk and (C4Str(O, 'rules_file') = C4Str(M.J, 'rules_file'));
    FRec.Add('G7', RulesOk, 'a pas_uses row lacks the document rules_file');

    var WithLine: Integer:= TT2g.LineOf(Fx.Text('WithForm.pas'), '  with btnTop do');
    var WClk: TArray<TJSONObject>:= Row(W.J, 'Click');
    var HasWith: Boolean:= False;
    for var O: TJSONObject in C4Kinds(W.J, 'migrate-check') do
      HasWith:= HasWith or (C4Int(O, 'line') = WithLine);
    FRec.Add('G10-0', HasWith, 'no migrate-check at the with line ' + IntToStr(WithLine));
    var LineTexts: TArray<string>:= (if Length(WClk) = 1 then C4Strs(WClk[0], 'lines') else nil);
    FRec.Add('G10-1', (Length(WClk) = 1) and MatchText(IntToStr(WithLine + 1), LineTexts) and MatchText(IntToStr(WithLine + 2), LineTexts) and (C4Int(WClk[0], 'count') = 2),
      'Click rows=' + IntToStr(Length(WClk)) + ' lines=' + string.Join(',', LineTexts));
    FRec.Add('G10-2', Length(C4Kinds(W.J, 'migrate-applied')) = 1, 'migrate-applied items: ' + IntToStr(Length(C4Kinds(W.J, 'migrate-applied'))));

    var V: TDLRunResult:= TT2g.Eng(Fx, ['convert-validate', '--rules', Fx.P('refused.rules')]);
    var RulesText: string:= Fx.Text('refused.rules');
    FRec.Add('G3-0', (V.ExitCode = 0) and C4Rx(V.StdOut, '(?m)^OK\s*$'), 'exit=' + IntToStr(V.ExitCode) + ' ' + V.StdOut);
    FRec.Add('G3-1', C4Rx(V.StdOut, Format('(?m)^line %d: warning: #migrate .*scoped', [TT2g.LineOf(RulesText, '#migrate TSrcBtn:Click -> Press')])), V.StdOut);
    FRec.Add('G3-2', C4Rx(V.StdOut, Format('(?m)^line %d: warning: #migrate .*replacement templates', [TT2g.LineOf(RulesText, '#migrate Count -> Items.Count')])), V.StdOut);
    FRec.Add('G3-3', not C4Rx(V.StdOut, Format('(?m)^line (%d|%d|%d): warning: #migrate', [TT2g.LineOf(RulesText, '#migrate Hint -> DL_NONE'),
      TT2g.LineOf(RulesText, '#migrate Click -> Press'), TT2g.LineOf(RulesText, '#migrate Early -> Later')])), V.StdOut);
    var V2: TDLRunResult:= TT2g.Eng(Fx, ['convert-validate', '--rules', Fx.P('dlnone.rules')]);
    FRec.Add('G3-4', not C4Rx(V2.StdOut, 'warning: #migrate'), V2.StdOut);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2g1MigrateGapsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1MigrateGapsTest.G1MigrateGapsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1MigrateGapsCheck', ['V', 'G8-0', 'G8-1', 'G8-2', 'G8-3', 'G8-4', 'G9-0', 'G9-1', 'G11', 'G4-1', 'G4-2', 'G4-3', 'G7', 'G10-0', 'G10-1', 'G10-2',
    'G3-0', 'G3-1', 'G3-2', 'G3-3', 'G3-4']);
  TDUnitX.RegisterTestFixture(TDLT2g1MigrateGapsTest);

end.
