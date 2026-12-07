unit DLT.T4bs6.Copybind;

/// <summary>Twin of run_v167_COPYBIND.ps1 (DTEST4B slice 6, 1.68): a generic container whose library unit the project holds as a COND-SEL PROJECT COPY (settings.conditionalCopies auto) types its elements exactly as through the library unit: List[i].Member binds to the element type's member, the subscript fact (ref_subscript_types) and the element fact (ref_element_types) name the element type for an alias of TList, TList spelled out, TObjectList and TDictionary; the project's own routines still win beside the copy's, and a project's OWN TList still makes the library recognizers decline.</summary>
/// <remarks>Same 29 checks as the runner (one test per Check line). Fixture tests\fixtures\v167\copybind is copied into the scratch folder; lib\ becomes a LIBRARY root through a registry fixture (the environment variable DRAGLINT_TEST_BDS_REGISTRY, set around the spawned engine calls and restored in the finally), a private library index is built over lib\, ProjG is indexed with conditionalCopies off (control) and auto, ProjH with no library root. Every index call is a SPAWNED engine (DLT.T3s1.Common); the read-only sql queries run through TTwinKit with --limit 0. Category t4bs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_COPYBIND.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs6')]
  TDLT4bs6CopybindTest = class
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
    procedure T1CopybindCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  EnvReg = 'DRAGLINT_TEST_BDS_REGISTRY';
  MarkerCount = 4;

type
  TCbCtx = class
  public
    Fx: TC4Fx;  // dl:ok public-field@32ce -- REVIEWED 2026-12-06 DTEST4B: fixture helper class of the twin: plain data holder read by the test body, a property adds nothing
    Work: string;  // dl:ok public-field@a5f1 -- REVIEWED 2026-12-06 DTEST4B: fixture helper class of the twin: plain data holder read by the test body, a property adds nothing
    CopyPath: string;  // dl:ok public-field@190f -- REVIEWED 2026-12-06 DTEST4B: fixture helper class of the twin: plain data holder read by the test body, a property adds nothing
    function Sql(const pDb, pQ: string): TTwinRows;
    function Copies(const pDb: string): TTwinRows;
    function Snap(const pDb: string; const pLines: TArray<Integer>): TArray<string>;
    function GOnlyAt(const pDb: string; pC1Line: Integer): string;
    function RoutineAt(const pDb: string; pLine: Integer; const pName: string): string;
    function ClassesOnlyAt(const pDb: string): string;
    function TypeAt(const pDb: string; pLine: Integer; const pKind, pName: string): string;
    function BindingAt(const pDb: string; pLine: Integer; const pName: string): string;
    function AnswerAt(const pDb: string; pLine: Integer; const pKind, pName: string; pNth: Integer = 1): string;
  end;

function TCbCtx.Sql(const pDb, pQ: string): TTwinRows;
begin
  Result:= TTwinKit.Sql(Fx, pDb, pQ, '0');
end;

function TCbCtx.Copies(const pDb: string): TTwinRows;
begin
  Result:= Sql(pDb, 'SELECT f.path AS path, c.symbols AS sym FROM project_copies c JOIN files f ON f.id = c.file_id ORDER BY f.path');
end;

function TCbCtx.Snap(const pDb: string; const pLines: TArray<Integer>): TArray<string>;
const
  Names: array[0..MarkerCount - 1, 0..1] of string = (('AToks', 'Kind'), ('ADirect', 'Kind'), ('AObjs', 'Size'), ('AMap', 'Kind'));
begin
  var Rows: TTwinRows:= Sql(pDb, 'SELECT r.start_line AS ln, r.kind AS kind, r.name_text AS nm, s.qualified_name AS q, et.type_qname AS et, st.type_qname AS st '
    + 'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN ref_element_types et ON et.ref_id = r.id '
    + 'LEFT JOIN ref_subscript_types st ON st.ref_id = r.id WHERE lower(f.path) LIKE ''%\gmain.pas''');
  SetLength(Result, MarkerCount);
  for var M: Integer:= 0 to MarkerCount - 1 do
  begin
    var Ln: string:= IntToStr(pLines[M]);
    var ListN: Integer:= 0;
    var ListSt: string:= '';
    var MemN: Integer:= 0;
    var MemQ: string:= '';
    var MemEt: string:= '';
    for var R: Integer:= 0 to Rows.Count - 1 do
      if Rows.Cell(R, 'ln') = Ln then
      begin
        if (Rows.Cell(R, 'kind') = 'read') and (Rows.Cell(R, 'nm') = Names[M, 0]) then
        begin
          Inc(ListN);
          ListSt:= Rows.Cell(R, 'st');
        end;
        if (Rows.Cell(R, 'kind') = 'member-access') and (Rows.Cell(R, 'nm') = Names[M, 1]) then
        begin
          Inc(MemN);
          MemQ:= Rows.Cell(R, 'q');
          MemEt:= Rows.Cell(R, 'et');
        end;
      end;
    var Mq: string:= (if MemN = 1 then (if MemQ <> '' then MemQ else 'none') else 'members=' + IntToStr(MemN));
    var Me: string:= (if (MemN = 1) and (MemEt <> '') then MemEt else '-');
    var Ls: string:= (if (ListN = 1) and (ListSt <> '') then ListSt else '-');
    Result[M]:= 'm=' + Mq + '|e=' + Me + '|s=' + Ls;
  end;
end;

function TCbCtx.GOnlyAt(const pDb: string; pC1Line: Integer): string;
begin
  var G: TTwinRows:= Sql(pDb, 'SELECT f2.path AS p FROM refs r JOIN files f ON f.id = r.file_id JOIN call_edges ce ON ce.ref_id = r.id '
    + 'JOIN symbols s ON s.id = ce.target_symbol_id JOIN files f2 ON f2.id = s.file_id '
    + 'WHERE lower(f.path) LIKE ''%\gmain.pas'' AND r.kind = ''call'' AND r.name_text = ''GOnly'' AND r.start_line = ' + IntToStr(pC1Line));
  if G.Count = 1 then  // dl:ok ifthen-to-if-expression@11dc -- REVIEWED 2026-12-06 DTEST4B: the Exit form mirrors the runner branches one to one
    Result:= (if LowerCase(G.Cell(0, 'p')) = CopyPath then 'copy' else 'other')
  else
    Result:= 'edges=' + IntToStr(G.Count);
end;

function TCbCtx.RoutineAt(const pDb: string; pLine: Integer; const pName: string): string;
begin
  var G: TTwinRows:= Sql(pDb, 'SELECT s.qualified_name AS q FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id '
    + 'WHERE lower(f.path) LIKE ''%\gmain.pas'' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + IntToStr(pLine));
  if G.Count <> 1 then
    Exit('refs=' + IntToStr(G.Count));
  Result:= (if G.Cell(0, 'q') <> '' then G.Cell(0, 'q') else 'none');
end;

function TCbCtx.ClassesOnlyAt(const pDb: string): string;
begin
  var G: TTwinRows:= Sql(pDb, 'SELECT f2.path AS p FROM refs r JOIN files f ON f.id = r.file_id JOIN symbols s ON s.id = r.symbol_id JOIN files f2 ON f2.id = s.file_id '
    + 'WHERE lower(f.path) LIKE ''%\ginit.pas'' AND r.kind = ''call'' AND r.name_text = ''GClassesOnly''');
  Result:= (if G.Count = 1 then TPath.GetFileName(G.Cell(0, 'p')) else 'bound=' + IntToStr(G.Count));
end;

function TCbCtx.TypeAt(const pDb: string; pLine: Integer; const pKind, pName: string): string;
begin
  var G: TTwinRows:= Sql(pDb, 'SELECT r.kind AS k, s.qualified_name AS q, t.type_qname AS tq, (SELECT f2.path FROM symbols s2 JOIN files f2 ON f2.id = s2.file_id WHERE s2.id = t.type_symbol_id) AS tp '
    + 'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN ref_types t ON t.ref_id = r.id '
    + 'WHERE lower(f.path) LIKE ''%\gmain.pas'' AND r.start_line = ' + IntToStr(pLine) + ' AND r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' ORDER BY r.start_col');
  if G.Count < 1 then
    Exit('refs=0');
  if pKind = 'type_use' then
    Exit('use:' + (if G.Cell(0, 'q') <> '' then G.Cell(0, 'q') else 'none'));
  Result:= G.Cell(0, 'tq') + '@' + (if G.Cell(0, 'tp') <> '' then TPath.GetFileName(G.Cell(0, 'tp')) else '-');
end;

function TCbCtx.BindingAt(const pDb: string; pLine: Integer; const pName: string): string;
begin
  var G: TTwinRows:= Sql(pDb, 'SELECT s.qualified_name AS q, (SELECT f2.path FROM files f2 WHERE f2.id = s.file_id) AS p, r.external_target AS x '
    + 'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id '
    + 'WHERE lower(f.path) LIKE ''%\gmain.pas'' AND r.start_line = ' + IntToStr(pLine) + ' AND r.kind = ''member-access'' AND r.name_text = ''' + pName + '''');
  if G.Count <> 1 then
    Exit('refs=' + IntToStr(G.Count));
  if G.Cell(0, 'q') <> '' then
    Exit('sym:' + G.Cell(0, 'q') + '@' + TPath.GetFileName(G.Cell(0, 'p')));
  if G.Cell(0, 'x') <> '' then
    Exit('ext:' + G.Cell(0, 'x'));
  Result:= 'none';
end;

function TCbCtx.AnswerAt(const pDb: string; pLine: Integer; const pKind, pName: string; pNth: Integer): string;
begin
  var G: TTwinRows:= Sql(pDb, 'SELECT s.qualified_name AS q, r.external_target AS x, (SELECT s2.qualified_name FROM symbols s2 WHERE s2.id = ce.target_symbol_id) AS t, ce.confidence AS c '
    + 'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id '
    + 'WHERE lower(f.path) LIKE ''%\gmain.pas'' AND r.start_line = ' + IntToStr(pLine) + ' AND r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' ORDER BY r.start_col');
  if G.Count < pNth then
    Exit('refs=' + IntToStr(G.Count));
  var R: Integer:= pNth - 1;
  if G.Cell(R, 'q') <> '' then
    Exit('sym:' + G.Cell(R, 'q'));
  if G.Cell(R, 't') <> '' then
    Exit('edge:' + G.Cell(R, 't') + '/' + G.Cell(R, 'c'));
  if G.Cell(R, 'x') <> '' then
    Exit('ext:' + G.Cell(R, 'x'));
  Result:= 'none';
end;

function MemberPart(const pS: string): string;
begin
  var P: TArray<string>:= pS.Split(['|']);
  Result:= P[0] + '|' + P[1];
end;

function SubPart(const pS: string): string;
begin
  Result:= pS.Split(['|'])[2];
end;

function SnapText(const pKeys: TArray<string>; const pVals: TArray<string>): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(pKeys) do  // dl:ok index-possibly-out-of-range@71d1 -- REVIEWED 2026-12-06 DTEST4B: both arrays are built in lock step from the same marker list
    Result:= Result + (if Result = '' then '' else '; ') + pKeys[I] + '=' + pVals[I];
end;

function RegistryJson(const pLib: string): string;
begin
  var Win: TJSONObject:= TJSONObject.Create;
  Win.AddPair('Search Path', pLib);
  Win.AddPair('Browsing Path', '');
  var Win64: TJSONObject:= TJSONObject.Create;
  Win64.AddPair('Search Path', pLib);
  Win64.AddPair('Browsing Path', '');
  var Lb: TJSONObject:= TJSONObject.Create;
  Lb.AddPair('Win32', Win);
  Lb.AddPair('Win64', Win64);
  var Ver: TJSONObject:= TJSONObject.Create;
  Ver.AddPair('RootDir', 'C:\NoStudio');  // dl:ok hardcoded-absolute-path@7690 -- REVIEWED 2026-12-06 DTEST4B: installed-Firebird probe / registry fixture value copied from the runner, no file is written there
  Ver.AddPair('Library', Lb);
  Ver.AddPair('Environment Variables', TJSONObject.Create);
  var Top: TJSONObject:= TJSONObject.Create;
  try
    Top.AddPair('37.0', Ver);
    Result:= Top.ToJSON;
  finally
    Top.Free;
  end;
end;

procedure TDLT4bs6CopybindTest.SetupFixture;  // dl:ok cyclomatic-complexity@734d -- REVIEWED 2026-12-06 DTEST4B: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
const
  WantMember: array[0..MarkerCount - 1] of string = ('m=GMain.TTok.Kind|e=GMain.TTok', 'm=GMain.TTok.Kind|e=GMain.TTok', 'm=GMain.TItem.Size|e=GMain.TItem', 'm=GMain.TTok.Kind|e=GMain.TTok');
  What: array[0..MarkerCount - 1] of string = ('alias TTokList = TList<TTok> (YADF shape)', 'TList<TTok>', 'TObjectList<TItem>', 'TDictionary<string, TTok> (value type)');
  LibUnit = 'System.Generics.Collections.pas';
  CopiesProj = 'System.Classes.pas=proj_g,System.Generics.Collections.pas=proj_g';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs6cb');
  var Ctx: TCbCtx:= TCbCtx.Create;
  var SavedReg: string:= GetEnvironmentVariable(EnvReg);
  try
    var Work: string:= Fx.P('fx');
    TDirectory.Copy(TDLPaths.Repo('tests\fixtures\v167\copybind'), Work);
    Fx.Cwd:= Work;
    var Lib: string:= TPath.Combine(Work, 'lib');
    Ctx.Fx:= Fx;
    Ctx.Work:= Work;
    Ctx.CopyPath:= LowerCase(TPath.Combine(Lib, LibUnit));
    // lib\ is a registry library path (the closure stops there); the fixture replaces the whole registry.
    var RegFix: string:= Fx.P('bds-registry.json');
    TFile.WriteAllText(RegFix, RegistryJson(Lib), TEncoding.ASCII);
    var RegOwn: string:= Fx.P('bds-registry-own.json');
    TFile.WriteAllText(RegOwn, RegistryJson(''), TEncoding.ASCII);
    SetEnvironmentVariable(EnvReg, PChar(RegFix));
    var SetCopies: TProc<string>:=
      procedure(pValue: string)
      begin
        TFile.WriteAllText(TPath.Combine(Work, '.drag-lint.json'), '{ "settings": { "conditionalCopies": "' + pValue + '" } }', TEncoding.ASCII);
      end;
    // marker -> 1-based line of GMain.pas
    var Src: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Work, 'GMain.pas'));
    var Mk: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    try
      for var I: Integer:= 0 to High(Src) do
      begin
        var M: TMatch:= TRegEx.Match(Src[I], '// ([GCRTA]\d+)\b');
        if M.Success then
          Mk.AddOrSetValue(M.Groups[1].Value, I + 1);
      end;
      // ---- I: the private library (folder index over lib\ = built-ins), the markers ----
      var LibDb: string:= Fx.P('library.sqlite');
      var RL: TDLProcResult:= TT3.Go(Fx, ['index', Lib, '--db', LibDb]);
      FRec.Add('I1 private library index over lib\ built', (RL.ExitCode = 0) and TFile.Exists(LibDb), RL.Both);
      FRec.Add('I2 the markers G1..G4, C1, R1, R2, T1, T2, A1, A2 are found in GMain.pas', (Mk.Count = 11) and Mk.ContainsKey('C1') and Mk.ContainsKey('R2') and Mk.ContainsKey('T2') and Mk.ContainsKey('A2'), IntToStr(Mk.Count));  // dl:ok magic-literal@fad6 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
      var C1Line: Integer:= Mk['C1'];
      var R1Line: Integer:= Mk['R1'];
      var R2Line: Integer:= Mk['R2'];
      var T1Line: Integer:= Mk['T1'];
      var T2Line: Integer:= Mk['T2'];
      var A1Line: Integer:= Mk['A1'];
      var A2Line: Integer:= Mk['A2'];
      var PickLine: Integer:= 0;
      for var I: Integer:= 0 to High(Src) do
        if Src[I].StartsWith('function Pick(') then
        begin
          PickLine:= I + 1;
          Break;
        end;
      var Keys: TArray<string>:= ['G1', 'G2', 'G3', 'G4'];
      var GLines: TArray<Integer>:= nil;
      for var K: string in Keys do
        GLines:= GLines + [Mk[K]];
      var WantAll: TArray<string>:= nil;
      for var I: Integer:= 0 to MarkerCount - 1 do
        WantAll:= WantAll + [WantMember[I]];
      var G2Line: Integer:= Mk['G2'];
      // ---- P: control, conditionalCopies off -- the library answers ----
      SetCopies('off');
      var DbOff: string:= Fx.P('projG-off.sqlite');
      var RO: TDLProcResult:= TT3.Go(Fx, ['index', '--project', TPath.Combine(Work, 'ProjG.dproj'), '--db', DbOff, '--library-db', LibDb]);
      var OffRows: TTwinRows:= Ctx.Sql(DbOff, 'SELECT lower(path) AS p FROM files');
      var OffHasCopy: Boolean:= False;
      for var R: Integer:= 0 to OffRows.Count - 1 do
        if OffRows.Cell(R, 'p') = Ctx.CopyPath then
          OffHasCopy:= True;
      FRec.Add('I3 control: ProjG indexed with copies off -- no project_copies row, the container unit not in the project index', (RO.ExitCode = 0) and (Ctx.Copies(DbOff).Count = 0) and not OffHasCopy, RO.Both);
      var C: TArray<string>:= Ctx.Snap(DbOff, GLines);
      var Cm: TArray<string>:= nil;
      for var S: string in C do
        Cm:= Cm + [MemberPart(S)];
      FRec.Add('P1 control: through the LIBRARY unit every marker binds its member, and the element fact names the element type', SnapText(Keys, Cm) = SnapText(Keys, WantAll), 'got:  ' + SnapText(Keys, Cm));
      FRec.Add('P2 control: the list subscript fact (ref_subscript_types) names the element type for G1..G3', (SubPart(C[0]) = 's=GMain.TTok') and (SubPart(C[1]) = 's=GMain.TTok') and (SubPart(C[2]) = 's=GMain.TItem'), SnapText(Keys, C));
      FRec.Add('P3 control: C1 ADirect.GOnly has no edge (the library build of the container unit has no GOnly)', Ctx.GOnlyAt(DbOff, C1Line) = 'edges=0', Ctx.GOnlyAt(DbOff, C1Line));
      var R1o: string:= Ctx.RoutineAt(DbOff, R1Line, 'GText');
      var R2o: string:= Ctx.RoutineAt(DbOff, R2Line, 'GYear');
      FRec.Add('P6 control: through the library R1 GText(..) and R2 GYear bind to the project''s own GUtil routines', (R1o = 'GUtil.GText') and (R2o = 'GUtil.GYear'), 'R1 ' + R1o + '  R2 ' + R2o);
      var To1: string:= Ctx.TypeAt(DbOff, PickLine, 'type_use', 'TArray');
      var To2: string:= Ctx.TypeAt(DbOff, T1Line, 'read', 'AArr');
      var To3: string:= Ctx.TypeAt(DbOff, T2Line, 'member-access', 'Create');
      var A1o: string:= Ctx.BindingAt(DbOff, A1Line, 'Count');
      FRec.Add('P9 control: through the library A1 AToks.Count (alias of TList<TTok>) answers the library name', A1o = 'ext:System.Generics.Collections.TList.Count', 'got ''' + A1o + '''');
      var A2o: string:= Ctx.AnswerAt(DbOff, A2Line, 'call', 'Add', 2);
      var X11o: string:= Ctx.AnswerAt(DbOff, G2Line, 'index-access', '[]');
      FRec.Add('P10 control: through the library the chained B.Add(K).Add(K) and the [] of G2 answer the library names', (A2o = 'ext:System.Classes.TBuilder.Add') and (X11o = 'ext:System.Generics.Collections.TList.Items'), 'A2 ''' + A2o + '''  G2[] ''' + X11o + '''');
      var X13o: string:= Ctx.AnswerAt(DbOff, T2Line, 'member-access', 'Create');
      FRec.Add('P11 control: through the library T2 TList<TTok>.Create answers the library constructor by name', X13o = 'ext:System.Generics.Collections.TList.Create', 'got ''' + X13o + '''');
      FRec.Add('P8 control: through the library TArray<TTok> / TList<TTok>.Create are typed by text only (use unbound, TArray@-, TList@-)', (To1 + ' ' + To2 + ' ' + To3) = 'use:none TArray@- TList@-', To1 + ' ' + To2 + ' ' + To3);
      // ---- X: conditionalCopies auto -- the container units are project copies ----
      SetCopies('auto');
      var DbAuto: string:= Fx.P('projG-auto.sqlite');
      var RA: TDLProcResult:= TT3.Go(Fx, ['index', '--project', TPath.Combine(Work, 'ProjG.dproj'), '--db', DbAuto, '--library-db', LibDb]);
      var CA: TTwinRows:= Ctx.Copies(DbAuto);
      var CLeaf: string:= '';
      for var R: Integer:= 0 to CA.Count - 1 do
        CLeaf:= CLeaf + (if CLeaf = '' then '' else ',') + TPath.GetFileName(CA.Cell(R, 'path')) + '=' + CA.Cell(R, 'sym');
      FRec.Add('I4 copies auto: System.Classes.pas and System.Generics.Collections.pas copied, attributed to proj_g', (RA.ExitCode = 0) and (CLeaf = CopiesProj), 'copies: ' + CLeaf + #10 + RA.Both);
      FRec.Add('I5 the copy is live: C1 ADirect.GOnly (project build only) binds into the project copy', Ctx.GOnlyAt(DbAuto, C1Line) = 'copy', Ctx.GOnlyAt(DbAuto, C1Line));
      var X: TArray<string>:= Ctx.Snap(DbAuto, GLines);
      for var I: Integer:= 0 to MarkerCount - 1 do
        FRec.Add('X' + IntToStr(I + 1) + ' ' + Keys[I] + ' ' + What[I] + ' through the COPY: member bound, element + subscript facts as through the library', X[I] = C[I], 'copy ''' + X[I] + '''  library ''' + C[I] + '''');
      FRec.Add('X5 the copy run answers every marker exactly like the library run', SnapText(Keys, X) = SnapText(Keys, C), 'library: ' + SnapText(Keys, C) + #10'      copy:    ' + SnapText(Keys, X));
      var R1a: string:= Ctx.RoutineAt(DbAuto, R1Line, 'GText');
      var R2a: string:= Ctx.RoutineAt(DbAuto, R2Line, 'GYear');
      FRec.Add('X6 R1 bare call GText(..): the project''s own GUtil.GText still wins beside the COPY''s System.Classes.GText', R1a = 'GUtil.GText', 'got ''' + R1a + '''');
      FRec.Add('X7 R2 parenless GYear: the project''s own GUtil.GYear still wins beside the COPY''s System.Classes.GYear', R2a = 'GUtil.GYear', 'got ''' + R2a + '''');
      FRec.Add('P7 control: GClassesOnly, declared only by the copy, still binds into it (a copy routine alone is not dropped)', Ctx.ClassesOnlyAt(DbAuto) = 'System.Classes.pas', Ctx.ClassesOnlyAt(DbAuto));
      var Tu: string:= Ctx.TypeAt(DbAuto, PickLine, 'type_use', 'TArray');
      var Ta: string:= Ctx.TypeAt(DbAuto, T1Line, 'read', 'AArr');
      var Tc: string:= Ctx.TypeAt(DbAuto, T2Line, 'member-access', 'Create');
      FRec.Add('X8 T1 TArray<TTok> through the COPY: the type use and the AArr read are NOT the copy''s non-generic class TArray (as the library: unbound, text TArray)', (Tu = 'use:none') and (Ta = 'TArray@-'), 'use ''' + Tu + '''  AArr ''' + Ta + '''');
      var A1a: string:= Ctx.BindingAt(DbAuto, A1Line, 'Count');
      FRec.Add('X10 A1 AToks.Count through the COPY: the alias of a copied generic still answers -- bound to the copy''s TList.Count', A1a = 'sym:System.Generics.Collections.TList.Count@System.Generics.Collections.pas', 'got ''' + A1a + '''');
      var A2a: string:= Ctx.AnswerAt(DbAuto, A2Line, 'call', 'Add', 2);
      var X11a: string:= Ctx.AnswerAt(DbAuto, G2Line, 'index-access', '[]');
      FRec.Add('X11 the [] of G2 (ADirect: TList<TTok>) through the COPY still answers -- the copy''s TList.Items, the member the library run names', (X11a = 'sym:' + X11o.Substring(4)) or (X11a = 'edge:' + X11o.Substring(4) + '/certain'), 'copy ''' + X11a + '''  library ''' + X11o + '''');  // dl:ok magic-literal@d21e -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
      FRec.Add('X12 A2 the chained .Add(K) on a COPY class whose first Add is an overload tie still answers (an edge into the copy or the library name)', A2a <> 'none', 'got ''' + A2a + '''');
      var X13a: string:= Ctx.AnswerAt(DbAuto, T2Line, 'member-access', 'Create');
      FRec.Add('X13 T2 TList<TTok>.Create through the COPY binds the copy''s generic TList.Create (the class-ref receiver keeps its type arguments)', (X13a = 'sym:System.Generics.Collections.TList.Create') or X13a.StartsWith('edge:System.Generics.Collections.TList.Create/'), 'got ''' + X13a + '''');
      FRec.Add('X9 T2 TList<TTok>.Create through the COPY: typed by the generic TList, never the non-generic System.Classes TList', Tc = 'System.Generics.Collections.TList@System.Generics.Collections.pas', 'got ''' + Tc + '''');
      // ---- P: the filter's control -- ProjH lists the two container units WITH an in-path: the project's OWN units ----
      SetCopies('off');
      SetEnvironmentVariable(EnvReg, PChar(RegOwn));
      var DbOwn: string:= Fx.P('projH-own.sqlite');
      var RH: TDLProcResult:= TT3.Go(Fx, ['index', '--project', TPath.Combine(Work, 'ProjH.dproj'), '--db', DbOwn, '--library-db', LibDb]);
      SetEnvironmentVariable(EnvReg, PChar(RegFix));
      var OwnRows: TTwinRows:= Ctx.Sql(DbOwn, 'SELECT lower(path) AS p FROM files');
      var OwnCopy: Integer:= 0;
      for var R: Integer:= 0 to OwnRows.Count - 1 do
        if OwnRows.Cell(R, 'p') = Ctx.CopyPath then
          Inc(OwnCopy);
      FRec.Add('P4 ProjH: the container units are indexed as project units, no project_copies row', (RH.ExitCode = 0) and (Ctx.Copies(DbOwn).Count = 0) and (OwnCopy = 1), RH.Both);
      var Z: TArray<string>:= Ctx.Snap(DbOwn, GLines);
      FRec.Add('P5 control: a TList the project declares ITSELF still makes the library recognizer decline (G1, G2 unbound)', (MemberPart(Z[0]) = 'm=none|e=-') and (MemberPart(Z[1]) = 'm=none|e=-'), SnapText(Keys, Z));
    finally
      Mk.Free;
    end;
  finally
    SetEnvironmentVariable(EnvReg, (if SavedReg = '' then nil else PChar(SavedReg)));
    Ctx.Free;
    Fx.Free;
  end;
end;

procedure TDLT4bs6CopybindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs6CopybindTest.T1CopybindCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CopybindCheck', [
    'I1 private library index over lib\ built',
    'I2 the markers G1..G4, C1, R1, R2, T1, T2, A1, A2 are found in GMain.pas',
    'I3 control: ProjG indexed with copies off -- no project_copies row, the container unit not in the project index',
    'P1 control: through the LIBRARY unit every marker binds its member, and the element fact names the element type',
    'P2 control: the list subscript fact (ref_subscript_types) names the element type for G1..G3',
    'P3 control: C1 ADirect.GOnly has no edge (the library build of the container unit has no GOnly)',
    'P6 control: through the library R1 GText(..) and R2 GYear bind to the project''s own GUtil routines',
    'P9 control: through the library A1 AToks.Count (alias of TList<TTok>) answers the library name',
    'P10 control: through the library the chained B.Add(K).Add(K) and the [] of G2 answer the library names',
    'P11 control: through the library T2 TList<TTok>.Create answers the library constructor by name',
    'P8 control: through the library TArray<TTok> / TList<TTok>.Create are typed by text only (use unbound, TArray@-, TList@-)',
    'I4 copies auto: System.Classes.pas and System.Generics.Collections.pas copied, attributed to proj_g',
    'I5 the copy is live: C1 ADirect.GOnly (project build only) binds into the project copy',
    'X1 G1 alias TTokList = TList<TTok> (YADF shape) through the COPY: member bound, element + subscript facts as through the library',
    'X2 G2 TList<TTok> through the COPY: member bound, element + subscript facts as through the library',
    'X3 G3 TObjectList<TItem> through the COPY: member bound, element + subscript facts as through the library',
    'X4 G4 TDictionary<string, TTok> (value type) through the COPY: member bound, element + subscript facts as through the library',
    'X5 the copy run answers every marker exactly like the library run',
    'X6 R1 bare call GText(..): the project''s own GUtil.GText still wins beside the COPY''s System.Classes.GText',
    'X7 R2 parenless GYear: the project''s own GUtil.GYear still wins beside the COPY''s System.Classes.GYear',
    'P7 control: GClassesOnly, declared only by the copy, still binds into it (a copy routine alone is not dropped)',
    'X8 T1 TArray<TTok> through the COPY: the type use and the AArr read are NOT the copy''s non-generic class TArray (as the library: unbound, text TArray)',
    'X10 A1 AToks.Count through the COPY: the alias of a copied generic still answers -- bound to the copy''s TList.Count',
    'X11 the [] of G2 (ADirect: TList<TTok>) through the COPY still answers -- the copy''s TList.Items, the member the library run names',
    'X12 A2 the chained .Add(K) on a COPY class whose first Add is an overload tie still answers (an edge into the copy or the library name)',
    'X13 T2 TList<TTok>.Create through the COPY binds the copy''s generic TList.Create (the class-ref receiver keeps its type arguments)',
    'X9 T2 TList<TTok>.Create through the COPY: typed by the generic TList, never the non-generic System.Classes TList',
    'P4 ProjH: the container units are indexed as project units, no project_copies row',
    'P5 control: a TList the project declares ITSELF still makes the library recognizer decline (G1, G2 unbound)']);
  TDUnitX.RegisterTestFixture(TDLT4bs6CopybindTest);

end.
