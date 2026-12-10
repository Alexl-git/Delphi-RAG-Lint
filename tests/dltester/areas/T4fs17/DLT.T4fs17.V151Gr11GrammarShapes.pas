unit DLT.T4fs17.V151Gr11GrammarShapes;

/// <summary>Twin of run_v151_GR11_grammar_shapes.ps1 (v151 GR11): the extractor reads the grammar v1.4.11 / v1.4.12 shapes under BOTH define states (A: the fixtures as they are, GR11_ALT undefined; B: the same files with {$DEFINE GR11_ALT} inserted after the unit line): P1 no parse error in any fixture, C1-C3 code-page type declarations (type_use ref to the base AnsiString, a constant code page is a read bound to the constant, signature is the base type), L1-L3 numeric labels (routine extracted whole with bound parameter reads, no stray `end` ref, goto-statement fires on every active goto with a positive control), O1/O2 the class-body orphan members (B: they belong to TGr11Dock; A: ordinary class; the following class is intact; its inherited call is bound), I1 the include-root bare headers are routines.</summary>
/// <remarks>Twin of run_v151_GR11_grammar_shapes.ps1, check for check: 33 labels (15 in state A, 18 in state B, A before B; the three C1 checks of a state are one case each). The fixture folder tests\index\v151-gr11 is copied file by file into a scratch folder per state (state B inserts the define line after the first line of every .pas), indexed with the spawned private engine (`index --library-db none`, stdout and stderr merged like the runner's 2&gt;&amp;1) from the repository root; the index is read with the engine's `sql --json` (positional rows) and `lint --library-db none --json` (stdout only). Fixture lines are located by text (case-insensitive first hit) in the state's own copy, so the inserted line cannot shift a check. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_v151_GR11_grammar_shapes.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17V151Gr11GrammarShapesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17Gr11Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  LabP1 = 'P1 no parse error in any fixture file';
  LabC1a = 'C1 code-page type #1 (1252) refers to its base AnsiString';
  LabC1b = 'C1 code-page type #2 (named constant) refers to its base AnsiString';
  LabC1c = 'C1 code-page type #3 (alternative) refers to its base AnsiString';
  LabC2 = 'C2 code page given by a constant is a read of it';
  LabC3 = 'C3 code-page type signature is the base type';
  LabL1a = 'L1 Gr11Jump extracted once as GR11Labels.Gr11Jump';
  LabL1b = 'L1 parameter reads around the numeric labels are bound';
  LabL2 = 'L2 no stray ''end'' ref';
  LabL3a = 'L3 goto-statement fires on every active goto (numeric target included)';
  LabL3b = 'L3 POSITIVE CONTROL: --disable goto-statement silences it';
  LabO1f = 'O1 orphan field belongs to TGr11Dock';
  LabO1m = 'O1 orphan method belongs to TGr11Dock';
  LabO1k = 'O1 orphan method is a method';
  LabO1h = 'O1 TGr11Dock keeps the THEN-branch heritage';
  LabO2d = 'O2 TGr11Dock is an ordinary class of TGr11Base with its members';
  LabO2a = 'O2 the class after the orphan is intact';
  LabO2c = 'O2 inherited call after the orphan is bound';
  LabI1 = 'I1 all three include-root headers are routines';

/// <summary>The runners' Get-Line: 1-based line of the first line holding the text (case-insensitive substring); a lost fixture line is a broken fixture.</summary>
/// <exception cref="EArgumentException">The fixture lost the line.</exception>
function FxLine(const pFile, pText: string): Integer;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
    if Pos(LowerCase(pText), LowerCase(Lines[I])) > 0 then  // dl:ok pos-for-contains@26fa -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
      Exit(I + 1);
  raise EArgumentException.Create('fixture ' + pFile + ' lost the line ''' + pText + '''');
end;

/// <summary>Whether a text is in a list (PowerShell -contains: case-insensitive).</summary>
function HasText(const pList: TArray<string>; const pText: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pText) then
      Exit(True);
end;

/// <summary>The label of a check in one state ('[A] P1 ...').</summary>
function Lab(const pState, pText: string): string;
begin
  Result:= '[' + pState + '] ' + pText;
end;

/// <summary>Copies the fixture folder into a scratch folder for one state (B inserts the define line after the first line of every .pas) and runs every check of the state.</summary>
procedure RunState(pRec: TC4Rec; pFx: TC4Fx; const pState: string);  // dl:ok cognitive-complexity@3f14, cyclomatic-complexity@8994 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
begin
  var Dir: string:= pFx.P(pState);
  TDirectory.CreateDirectory(Dir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\index\v151-gr11')) do
  begin
    var Text: string:= TFile.ReadAllText(F);
    if (pState = 'B') and SameText(ExtractFileExt(F), '.pas') then
    begin
      var I: Integer:= Text.IndexOf(#13#10);
      Text:= Text.Substring(0, I + 2) + '{$DEFINE GR11_ALT}' + #13#10 + Text.Substring(I + 2);
    end;
    TFile.WriteAllText(TPath.Combine(Dir, ExtractFileName(F)), Text, TEncoding.ASCII);
  end;
  var Db: string:= pFx.P(pState + '.sqlite');
  var Log: string:= TT3.Go(pFx, ['index', Dir, '--db', Db, '--library-db', 'none']).Both;

  // P1
  var Diag: string:= '';
  var DiagCount: Integer:= 0;
  for var L: string in Log.Replace(#13#10, #10).Split([#10]) do
    if L.ToLower.Contains('parse error') then
    begin
      Inc(DiagCount);
      Diag:= Diag + (if Diag = '' then '' else ' | ') + L;
    end;
  pRec.Add(Lab(pState, LabP1), DiagCount = 0, Diag);

  // C1-C3
  var Cp: string:= TPath.Combine(Dir, 'GR11CodePage.pas');
  var Ln1252: Integer:= FxLine(Cp, 'TGr11Ansi1252 = type AnsiString(1252)');
  var LnNamed: Integer:= FxLine(Cp, 'TGr11AnsiNamed = type AnsiString(CP_GR11)');
  var LnAlt: Integer:= FxLine(Cp, (if pState = 'B' then 'TGr11AnsiAlt = type AnsiString(65001)' else 'TGr11AnsiAlt = type AnsiString(1250)'));
  var Refs: TTwinRows:= TT3.Sql(pFx, Db, 'select r.kind, r.name_text, r.start_line, r.symbol_id, s.qualified_name from refs r join files f on f.id = r.file_id left join symbols s on s.id = r.symbol_id where f.path like ''%GR11CodePage.pas''');
  var C1Labs: TArray<string>:= [LabC1a, LabC1b, LabC1c];
  var C1Lines: TArray<Integer>:= [Ln1252, LnNamed, LnAlt];
  for var K: Integer:= 0 to 2 do
  begin
    var Hits: Integer:= 0;
    var OnLine: string:= '';
    for var R: Integer:= 0 to Refs.Count - 1 do
      if Refs.Cell(R, 'start_line') = C1Lines[K].ToString then
      begin
        OnLine:= OnLine + (if OnLine = '' then '' else ',') + Refs.Cell(R, 'kind') + ':' + Refs.Cell(R, 'name_text');
        if SameText(Refs.Cell(R, 'kind'), 'type_use') and SameText(Refs.Cell(R, 'name_text'), 'AnsiString') then
          Inc(Hits);
      end;
    pRec.Add(Lab(pState, C1Labs[K]), Hits = 1, 'refs on the line: ' + OnLine);
  end;
  var CpHits: Integer:= 0;
  var CpQn: string:= '';
  for var R: Integer:= 0 to Refs.Count - 1 do
    if SameText(Refs.Cell(R, 'kind'), 'read') and SameText(Refs.Cell(R, 'name_text'), 'CP_GR11') and (Refs.Cell(R, 'start_line') = LnNamed.ToString) then
    begin
      if CpHits = 0 then
        CpQn:= Refs.Cell(R, 'qualified_name');
      Inc(CpHits);
    end;
  pRec.Add(Lab(pState, LabC2), (CpHits = 1) and SameText(CpQn, 'GR11CodePage.CP_GR11'), 'hits=' + CpHits.ToString + ' qn=' + CpQn);
  var Sig: TTwinRows:= TT3.Sql(pFx, Db, 'select name, signature from symbols where name in (''TGr11Ansi1252'', ''TGr11AnsiNamed'', ''TGr11AnsiAlt'', ''TGr11Plain'')');
  var Bad: string:= '';
  var BadCount: Integer:= 0;
  for var R: Integer:= 0 to Sig.Count - 1 do
    if not SameText(Sig.Cell(R, 'signature'), 'AnsiString') then
    begin
      Inc(BadCount);
      Bad:= Bad + (if Bad = '' then '' else ',') + Sig.Cell(R, 'name') + '=' + Sig.Cell(R, 'signature');
    end;
  pRec.Add(Lab(pState, LabC3), BadCount = 0, Bad);

  // L1-L3
  var Lb: string:= TPath.Combine(Dir, 'GR11Labels.pas');
  var Jump: TTwinRows:= TT3.Sql(pFx, Db, 'select qualified_name from symbols where name = ''Gr11Jump''');
  pRec.Add(Lab(pState, LabL1a), (Jump.Count = 1) and SameText(Jump.Cell(0, 'qualified_name'), 'GR11Labels.Gr11Jump'), 'rows=' + Jump.Count.ToString);
  var PnLines: TArray<Integer>:= [FxLine(Lb, 'if pN > 0 then'), FxLine(Lb, 'Result := Result + pN')];
  var Pn: TTwinRows:= TT3.Sql(pFx, Db, 'select r.start_line, r.symbol_id from refs r join files f on f.id = r.file_id where f.path like ''%GR11Labels.pas'' and r.kind = ''read'' and r.name_text = ''pN''');
  var Seen: Integer:= 0;
  var Unbound: Integer:= 0;
  for var R: Integer:= 0 to Pn.Count - 1 do
    if TT3.Has(PnLines, StrToIntDef(Pn.Cell(R, 'start_line'), -1)) then
    begin
      Inc(Seen);
      if Pn.Cell(R, 'symbol_id') = '' then
        Inc(Unbound);
    end;
  pRec.Add(Lab(pState, LabL1b), (Seen = 2) and (Unbound = 0), 'seen=' + Seen.ToString + ' unbound=' + Unbound.ToString);
  var EndCall: TTwinRows:= TT3.Sql(pFx, Db, 'select r.start_line from refs r join files f on f.id = r.file_id where f.path like ''%GR11Labels.pas'' and r.name_text = ''end''');
  pRec.Add(Lab(pState, LabL2), EndCall.Count = 0, 'rows=' + EndCall.Count.ToString);
  var GotoLines: TArray<Integer>:= [FxLine(Lb, 'goto 99;')];
  if pState = 'B' then
    GotoLines:= GotoLines + [FxLine(Lb, 'goto Gr11Done;')];
  var Fl: TArray<TTwinFind>:= TT3.Finds(pFx, ['lint', Lb, '--db', Db, '--library-db', 'none', '--rule', 'goto-statement']);
  var Gl: TArray<Integer>:= TT3.LinesOf(Fl, 'goto-statement');
  var Missing: Integer:= 0;
  for var G: Integer in GotoLines do
    if not TT3.Has(Gl, G) then
      Inc(Missing);
  pRec.Add(Lab(pState, LabL3a), Missing = 0, 'fires at ' + TT3.Show(Gl) + '; expected ' + TT3.Show(GotoLines));
  var Off: TArray<TTwinFind>:= TT3.Finds(pFx, ['lint', Lb, '--db', Db, '--library-db', 'none', '--rule', 'goto-statement', '--disable', 'goto-statement']);
  pRec.Add(Lab(pState, LabL3b), Length(TT3.LinesOf(Off, 'goto-statement')) = 0);

  // O1 / O2
  var Os: TTwinRows:= TT3.Sql(pFx, Db, 'select s.kind, s.qualified_name, s.heritage from symbols s join files f on f.id = s.file_id where f.path like ''%GR11Orphan.pas''');
  var Q: TArray<string>:= nil;
  var DockCount: Integer:= 0;
  var DockHer: string:= '';
  var AfterCount: Integer:= 0;
  var AfterHer: string:= '';
  var MCount: Integer:= 0;
  var MKind: string:= '';
  for var R: Integer:= 0 to Os.Count - 1 do
  begin
    var Qn: string:= Os.Cell(R, 'qualified_name');
    Q:= Q + [Qn];
    if SameText(Qn, 'GR11Orphan.TGr11Dock') then
    begin
      Inc(DockCount);
      DockHer:= Os.Cell(R, 'heritage');
    end;
    if SameText(Qn, 'GR11Orphan.TGr11After') then
    begin
      Inc(AfterCount);
      AfterHer:= Os.Cell(R, 'heritage');
    end;
    if SameText(Qn, 'GR11Orphan.TGr11Dock.Gr11DockRun') then
    begin
      Inc(MCount);
      MKind:= Os.Cell(R, 'kind');
    end;
  end;
  var QText: string:= string.Join(',', Q);
  if pState = 'B' then
  begin
    pRec.Add(Lab(pState, LabO1f), HasText(Q, 'GR11Orphan.TGr11Dock.FGr11A') and (not HasText(Q, 'GR11Orphan.FGr11A')), QText);
    pRec.Add(Lab(pState, LabO1m), HasText(Q, 'GR11Orphan.TGr11Dock.Gr11DockRun') and (not HasText(Q, 'GR11Orphan.Gr11DockRun')), QText);
    pRec.Add(Lab(pState, LabO1k), (MCount = 1) and SameText(MKind, 'method'), 'count=' + MCount.ToString + ' kind=' + MKind);
    pRec.Add(Lab(pState, LabO1h), (DockCount = 1) and SameText(DockHer, 'TGr11Other'), 'count=' + DockCount.ToString + ' heritage=' + DockHer);
  end
  else
    pRec.Add(Lab(pState, LabO2d), (DockCount = 1) and SameText(DockHer, 'TGr11Base') and HasText(Q, 'GR11Orphan.TGr11Dock.FGr11A') and HasText(Q, 'GR11Orphan.TGr11Dock.Gr11DockRun'), QText);
  pRec.Add(Lab(pState, LabO2a), (AfterCount = 1) and SameText(AfterHer, 'TGr11Base') and HasText(Q, 'GR11Orphan.TGr11After.Gr11AfterRun'), QText);
  var Orr: TTwinRows:= TT3.Sql(pFx, Db, 'select r.symbol_id from refs r join files f on f.id = r.file_id where f.path like ''%GR11Orphan.pas'' and r.name_text = ''Gr11BaseRun'' and r.kind = ''call''');
  pRec.Add(Lab(pState, LabO2c), (Orr.Count = 1) and (Orr.Cell(0, 'symbol_id') <> ''), 'rows=' + Orr.Count.ToString);

  // I1
  var Inc_: TTwinRows:= TT3.Sql(pFx, Db, 'select s.name, s.kind from symbols s join files f on f.id = s.file_id where f.path like ''%GR11IncHeaders.inc'' and s.kind in (''procedure'', ''function'')');
  var Names: TArray<string>:= nil;
  for var R: Integer:= 0 to Inc_.Count - 1 do
    Names:= Names + [Inc_.Cell(R, 'name')];
  pRec.Add(Lab(pState, LabI1), HasText(Names, 'Gr11IncFirst') and HasText(Names, 'Gr11IncSecond') and HasText(Names, 'Gr11IncLast'), string.Join(',', Names));
end;

procedure TDLT4fs17V151Gr11GrammarShapesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-gr11');
  try
    Fx.Cwd:= TDLPaths.RepoRoot;
    RunState(FRec, Fx, 'A');
    RunState(FRec, Fx, 'B');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17V151Gr11GrammarShapesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17V151Gr11GrammarShapesTest.T1S17Gr11Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check labels of one state in the runner's order.</summary>
function StateIds(const pState: string; pBoth: Boolean): TArray<string>;  // dl:ok boolean-flag-parameter@238b -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
begin
  Result:= [Lab(pState, LabP1), Lab(pState, LabC1a), Lab(pState, LabC1b), Lab(pState, LabC1c), Lab(pState, LabC2), Lab(pState, LabC3),
    Lab(pState, LabL1a), Lab(pState, LabL1b), Lab(pState, LabL2), Lab(pState, LabL3a), Lab(pState, LabL3b)];
  if pBoth then  // dl:ok ifthen-to-if-expression@5d51 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
    Result:= Result + [Lab(pState, LabO1f), Lab(pState, LabO1m), Lab(pState, LabO1k), Lab(pState, LabO1h)]
  else
    Result:= Result + [Lab(pState, LabO2d)];
  Result:= Result + [Lab(pState, LabO2a), Lab(pState, LabO2c), Lab(pState, LabI1)];
end;

initialization
  TC4Registry.Add('T1S17Gr11Check', StateIds('A', False) + StateIds('B', True));
  TDUnitX.RegisterTestFixture(TDLT4fs17V151Gr11GrammarShapesTest);

end.
