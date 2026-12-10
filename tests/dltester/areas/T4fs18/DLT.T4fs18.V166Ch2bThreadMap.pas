unit DLT.T4fs18.V166Ch2bThreadMap;

/// <summary>Twin of run_v166_CH2b_thread_map.ps1: `ask thread-map` (the routines that run on threads and what they touch) over the fixture tests\fixtures\v166\CH2b\threads: the (entry, touch, target, mode, via, hops) table of thread_map.csv equals the pinned seven rows, meta.json pins the emitter counts (4 entries, 3 thread classes, 1 task, 1 UI, 1 marshalled, 2 globals, 3 writes, 1 shared, DI 2 = 1 singleton + 1 per-thread, hidden 0), the dot carries the colours and omits OnMainThread / TReportWorker.Report, every entry and touch is clickable; positive controls PC-1 (the comparer rejects a table with a row removed), PC-2 (ShowStatus wrapped in Synchronize: UiTouches 0, UiMarshalled 2), PC-3 (the GLastError write moved into the TTask lambda: SharedGlobals 2), PC-4 (--target filter and a refused unknown target), PC-5 (--cap 1: Hidden 3, the csv keeps 7 rows), PC-6 (an index without thread code is refused).</summary>
/// <remarks>Twin of run_v166_CH2b_thread_map.ps1. 13 checks plus the runner's -ExpectRed arm label, 1:1. The -ExpectRed arm only exists against the BASE engine (it must refuse thread-map as an unknown question); like the runner's default run it is not taken here and its label is recorded as 'SKIP-ARM'. The csv is parsed with a small RFC-4180 reader (Import-Csv), the meta.json emitter object with System.JSON, the newest csv / json / dot of the out root is picked by write time like the runner's Newest. The two variants edit a copy of the fixture units exactly as the runner's Edit-File does. Spawned private engine, scratch DBs and out roots. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_CH2b_thread_map.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18V166Ch2bThreadMapTest = class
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
    procedure T1S18ThreadMapCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.DotExe,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  Want: array[0..6] of string = (
    'StartBackground|di|ILog|singleton-per-thread||0',
    'TBaseWorker.Execute|di|ICache|singleton||0',
    'TBaseWorker.Execute|global|GCounter|write|CountUp|1',
    'TQuietWorker.Execute|ui-marshalled|SafeStatus|Queue|SafeStatus|1',
    'TReportWorker.Execute|global|GCounter|write|CountUp|1',
    'TReportWorker.Execute|global|GLastError|write||0',
    'TReportWorker.Execute|ui|TMainForm|write|ShowStatus|1');
  CsvCols = 6;
  CsvNames: array[0..CsvCols - 1] of string = ('entry', 'touch', 'target', 'mode', 'via', 'hops');

/// <summary>A sorted copy (ordinal) of a string array.</summary>
function Sorted(const pRows: TArray<string>): TArray<string>;
begin
  Result:= Copy(pRows);
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

/// <summary>The runner's Same: the two arrays joined by newline are identical (case-sensitive).</summary>
function Same(const pA, pB: TArray<string>): Boolean;
begin
  Result:= string.Join(#10, pA) = string.Join(#10, pB);
end;

/// <summary>The newest file (by write time, the last among equals) under pDir matching pFilter; '' when none.</summary>
function Newest(const pDir, pFilter: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pDir) then Exit;
  var Best: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pDir, pFilter, TSearchOption.soAllDirectories) do
  begin
    var T: TDateTime:= TFile.GetLastWriteTimeUtc(F);
    if (Result = '') or (T >= Best) then
    begin
      Result:= F;
      Best:= T;
    end;
  end;
end;

/// <summary>The emitter object of the newest meta.json (nil when absent; the caller frees the document through pDoc).</summary>
function MetaOf(const pOut: string; out pDoc: TJSONValue): TJSONObject;
begin
  Result:= nil;
  pDoc:= nil;
  var M: string:= Newest(pOut, 'meta.json');
  if M = '' then Exit;
  pDoc:= TJSONObject.ParseJSONValue(TFile.ReadAllText(M));
  if pDoc is TJSONObject then
    Result:= TJSONObject(pDoc).GetValue('emitter') as TJSONObject;
end;

/// <summary>An integer member of the emitter (-1 when absent).</summary>
function IntOf(pE: TJSONObject; const pKey: string): Integer;
begin
  Result:= -1;
  if (pE <> nil) and (pE.GetValue(pKey) <> nil) then
    Result:= StrToIntDef(pE.GetValue(pKey).Value, -1);
end;

/// <summary>The emitter as compact JSON (the runner's detail).</summary>
function MetaText(pE: TJSONObject): string;
begin
  Result:= if pE <> nil then pE.ToJSON else '';
end;

/// <summary>Splits one CSV record (RFC 4180 quotes) into fields.</summary>
function CsvFields(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Cur: string:= '';
  var Q: Boolean:= False;
  var I: Integer:= 1;
  while I <= Length(pLine) do
  begin
    var C: Char:= pLine[I];
    if Q then
    begin
      if (C = '"') and (I < Length(pLine)) and (pLine[I + 1] = '"') then
      begin
        Cur:= Cur + '"';  // dl:ok concat-in-loop@0e60 -- REVIEWED 2026-12-09 DTEST4F: short strings in a test harness, not a hot path
        Inc(I);
      end
      else if C = '"' then
        Q:= False
      else
        Cur:= Cur + C;  // dl:ok concat-in-loop@1bce -- REVIEWED 2026-12-09 DTEST4F: short strings in a test harness, not a hot path
    end
    else if C = '"' then
      Q:= True
    else if C = ',' then
    begin
      Result:= Result + [Cur];
      Cur:= '';
    end
    else
      Cur:= Cur + C;  // dl:ok concat-in-loop@1bce -- REVIEWED 2026-12-09 DTEST4F: short strings in a test harness, not a hot path
    Inc(I);
  end;
  Result:= Result + [Cur];
end;

/// <summary>The sorted "entry|touch|target|mode|via|hops" lines of the newest thread_map.csv (the runner's Rows-Of).</summary>
function RowsOf(const pOut: string): TArray<string>;
begin
  Result:= nil;
  var Csv: string:= Newest(pOut, 'thread_map.csv');
  if Csv = '' then Exit;
  var Lines: TArray<string>:= TFile.ReadAllText(Csv).Replace(#13#10, #10).Split([#10]);
  if Length(Lines) = 0 then Exit;
  var Head: TArray<string>:= CsvFields(Lines[0]);
  var Idx: TArray<Integer>;
  SetLength(Idx, CsvCols);
  for var K: Integer:= 0 to CsvCols - 1 do
  begin
    Idx[K]:= -1;
    for var H: Integer:= 0 to High(Head) do
      if SameText(Head[H], CsvNames[K]) then Idx[K]:= H;
  end;
  for var L: Integer:= 1 to High(Lines) do
  begin
    if Lines[L].Trim = '' then Continue;
    var F: TArray<string>:= CsvFields(Lines[L]);
    var Row: string:= '';
    for var K: Integer:= 0 to CsvCols - 1 do
      Row:= Row + (if K = 0 then '' else '|') + (if (Idx[K] >= 0) and (Idx[K] <= High(F)) then F[Idx[K]] else '');  // dl:ok manual-inrange@32a1 -- REVIEWED 2026-12-09 DTEST4F: bounds check on the CSV field index, clearer inline
    Result:= Result + [Row];
  end;
  Result:= Sorted(Result);
end;

/// <summary>Replaces pFrom by pTo in a file (ASCII), raising when pFrom is absent (the runner's Edit-File).</summary>
procedure EditFile(const pPath, pFrom, pTo: string);
begin
  var T: string:= TFile.ReadAllText(pPath);
  if not T.Contains(pFrom) then
    raise EInvalidOpException.Create('variant edit: ''' + pFrom + ''' not in ' + pPath);
  TFile.WriteAllText(pPath, T.Replace(pFrom, pTo), TEncoding.ASCII);
end;

/// <summary>A copy of the fixture units in a new folder (the runner's New-Variant, edit applied by the caller).</summary>
function NewVariant(pFx: TC4Fx; const pName, pFixture: string): string;
begin
  Result:= pFx.P(pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in TDirectory.GetFiles(pFixture, '*.pas') do
    TFile.Copy(F, TPath.Combine(Result, TPath.GetFileName(F)), True);
end;

procedure TDLT4fs18V166Ch2bThreadMapTest.SetupFixture;  // dl:ok cyclomatic-complexity@2460 -- REVIEWED 2026-12-09 DTEST4F: one fixture setup mirrors the runner's linear check list 1:1
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-threadmap');
  try
    TDirectory.CreateDirectory(Fx.P('cwd'));
    Fx.Cwd:= Fx.P('cwd');
    var IndexFixture: TProc<string, string>:= procedure(pDir, pDb: string)
      begin
        var R: TDLProcResult:= TT3.Go(Fx, ['index', pDir, '--db', pDb]);
        if R.ExitCode <> 0 then
          raise EInvalidOpException.Create('index failed: ' + R.Both);
      end;
    var Ask: TFunc<string, string, string, TArray<string>, TDLProcResult>:= function(pDb, pOut, pTarget: string; pExtra: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['ask', 'thread-map', '--target', pTarget, '--db', pDb, '--plain', '--out-root', pOut];
        SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotExe));
        try
          Result:= TT3.Go(Fx, A + pExtra);
        finally
          SetEnvironmentVariable('DRAGLINT_DOT', nil);
        end;
      end;

    var Fix: string:= TDLPaths.Repo('tests\fixtures\v166\CH2b\threads');
    var Db: string:= Fx.P('tm.sqlite');
    IndexFixture(Fix, Db);

    FRec.Add('RED thread-map refused as unknown question', True, 'SKIP-ARM: only with -ExpectRed against the BASE engine; this engine has thread-map');

    var WantSorted: TArray<string>:= Sorted(TArray<string>.Create(Want[0], Want[1], Want[2], Want[3], Want[4], Want[5], Want[6]));
    var O1: string:= Fx.P('t1');
    var R: TDLProcResult:= Ask(Db, O1, 'project', nil);
    FRec.Add('thread-map exits 0', R.ExitCode = 0, R.Both);
    var Got: TArray<string>:= RowsOf(O1);
    FRec.Add('the (entry, touch, target, mode, via, hops) table equals the pinned one', Same(Got, WantSorted), #10'  ' + string.Join(#10'  ', Got));
    var Doc: TJSONValue;
    var E: TJSONObject:= MetaOf(O1, Doc);
    try
      FRec.Add('meta pinned (4 entries: 3 classes + 1 task; 1 UI, 1 marshalled; 2 globals, 3 writes, 1 shared; DI 2 = 1 singleton + 1 per-thread)',
        (E <> nil) and (IntOf(E, 'Entries') = 4) and (IntOf(E, 'ThreadClasses') = 3) and (IntOf(E, 'TaskStarts') = 1) and (IntOf(E, 'UiTouches') = 1) and  // dl:ok boolean-expression-complexity@6c9d, magic-literal@6c9d -- REVIEWED 2026-12-09 DTEST4F: the runner's single meta-pinned check, 12 counts 1:1; REVIEWED 2026-12-09 DTEST4F: the runner's single meta-pinned check, counts 1:1; REVIEWED 2026-12-09 DTEST4F: the pinned expected counts of the runner
        (IntOf(E, 'UiMarshalled') = 1) and (IntOf(E, 'Globals') = 2) and (IntOf(E, 'GlobalWrites') = 3) and (IntOf(E, 'SharedGlobals') = 1) and  // dl:ok magic-literal@9361 -- REVIEWED 2026-12-09 DTEST4F: the pinned expected counts of the runner
        (IntOf(E, 'DiResolves') = 2) and (IntOf(E, 'DiSingletons') = 1) and (IntOf(E, 'DiPerThread') = 1) and (IntOf(E, 'Hidden') = 0), MetaText(E));
      var DotFile: string:= Newest(O1, '*.dot');
      var Dot: string:= if DotFile <> '' then TFile.ReadAllText(DotFile) else '';
      FRec.Add('dot: TMainForm node red, GCounter shared (2 threads), ILog per-thread green, ICache singleton orange',
        TRegEx.IsMatch(Dot, 'fillcolor="#F4B6BC"[^\]]*label="TMainForm\\n', [roIgnoreCase]) and TRegEx.IsMatch(Dot, 'label="GCounter\\n[^"]*2 threads', [roIgnoreCase]) and
        TRegEx.IsMatch(Dot, 'fillcolor="#E2F1EF"[^\]]*label="ILog\\n', [roIgnoreCase]) and TRegEx.IsMatch(Dot, 'fillcolor="#FBD9B5"[^\]]*label="ICache\\n', [roIgnoreCase]));
      FRec.Add('dot: no OnMainThread, no TReportWorker.Report entry', not TRegEx.IsMatch(Dot, 'OnMainThread', [roIgnoreCase]) and not TRegEx.IsMatch(Dot, 'TReportWorker\.Report', [roIgnoreCase]));
      var Clickable: Boolean:= (E <> nil) and (E.GetValue('AllClickable') is TJSONBool) and TJSONBool(E.GetValue('AllClickable')).AsBoolean;
      FRec.Add('every drawn entry and touch is clickable', Clickable, MetaText(E));
    finally
      Doc.Free;
    end;
    FRec.Add('PC-1 the comparer rejects the table with a row removed', not Same(Copy(Got, 1, Length(Got)), WantSorted));

    // PC-2: ShowStatus marshals itself
    var V2: string:= NewVariant(Fx, 'tv2', Fix);
    EditFile(TPath.Combine(V2, 'TMShared.pas'), 'begin'#13#10'  MainForm.StatusLabel.Caption:= pText;'#13#10'end;',
      'begin'#13#10'  TThread.Synchronize(nil, procedure begin MainForm.StatusLabel.Caption:= pText; end);'#13#10'end;');
    var DbV2: string:= Fx.P('tv2.sqlite');
    IndexFixture(V2, DbV2);
    var O2: string:= Fx.P('t2');
    Ask(DbV2, O2, 'project', nil);
    var D2: TJSONValue;
    var E2: TJSONObject:= MetaOf(O2, D2);
    try
      FRec.Add('PC-2 ShowStatus wraps Synchronize: UiTouches=0, UiMarshalled=2', (E2 <> nil) and (IntOf(E2, 'UiTouches') = 0) and (IntOf(E2, 'UiMarshalled') = 2), MetaText(E2));
    finally
      D2.Free;
    end;

    // PC-3: the write after the lambda moved into it
    var V3: string:= NewVariant(Fx, 'tv3', Fix);
    EditFile(TPath.Combine(V3, 'TMWorkers.pas'), 'Write(''x'');'#13#10'    end);'#13#10'  GLastError:= ''started'';',
      'Write(''x'');'#13#10'      GLastError:= ''started'';'#13#10'    end);');
    var DbV3: string:= Fx.P('tv3.sqlite');
    IndexFixture(V3, DbV3);
    var O3: string:= Fx.P('t3');
    Ask(DbV3, O3, 'project', nil);
    var D3: TJSONValue;
    var E3: TJSONObject:= MetaOf(O3, D3);
    try
      var Has: Boolean:= False;
      for var Row: string in RowsOf(O3) do
        if Row = 'StartBackground|global|GLastError|write||0' then Has:= True;
      FRec.Add('PC-3 GLastError written inside the TTask lambda: StartBackground writes it, SharedGlobals=2', (E3 <> nil) and (IntOf(E3, 'SharedGlobals') = 2) and Has, MetaText(E3));
    finally
      D3.Free;
    end;

    // PC-4: target filter
    var O4: string:= Fx.P('t4');
    R:= Ask(Db, O4, 'TQuietWorker', nil);
    var D4: TJSONValue;
    var E4: TJSONObject:= MetaOf(O4, D4);
    try
      FRec.Add('PC-4a --target TQuietWorker draws one entry', (R.ExitCode = 0) and (E4 <> nil) and (IntOf(E4, 'Entries') = 1), MetaText(E4));
    finally
      D4.Free;
    end;
    R:= Ask(Db, Fx.P('t4b'), 'NoSuchThing', nil);
    FRec.Add('PC-4b --target NoSuchThing is refused', (R.ExitCode <> 0) and TRegEx.IsMatch(R.Both, 'no thread entry', [roIgnoreCase]), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);

    // PC-5: cap
    var O5: string:= Fx.P('t5');
    R:= Ask(Db, O5, 'project', ['--cap', '1']);
    var D5: TJSONValue;
    var E5: TJSONObject:= MetaOf(O5, D5);
    try
      FRec.Add('PC-5 --cap 1: one entry drawn, Hidden=3, csv keeps all 7 rows', (R.ExitCode = 0) and (E5 <> nil) and (IntOf(E5, 'Hidden') = 3) and (Length(RowsOf(O5)) = 7), MetaText(E5));  // dl:ok magic-literal@5b2f -- REVIEWED 2026-12-09 DTEST4F: the pinned expected counts of the runner
    finally
      D5.Free;
    end;

    // PC-6: no thread code
    var DbN: string:= Fx.P('nothread.sqlite');
    IndexFixture(TDLPaths.Repo('tests\fixtures\v166\CH2b\findings'), DbN);
    R:= Ask(DbN, Fx.P('t6'), 'project', nil);
    FRec.Add('PC-6 an index without thread code is refused (NO thread code)', (R.ExitCode <> 0) and TRegEx.IsMatch(R.Both, 'NO thread code', [roIgnoreCase]), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18V166Ch2bThreadMapTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18V166Ch2bThreadMapTest.T1S18ThreadMapCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18ThreadMapCheck', ['RED thread-map refused as unknown question', 'thread-map exits 0', 'the (entry, touch, target, mode, via, hops) table equals the pinned one',
    'meta pinned (4 entries: 3 classes + 1 task; 1 UI, 1 marshalled; 2 globals, 3 writes, 1 shared; DI 2 = 1 singleton + 1 per-thread)',
    'dot: TMainForm node red, GCounter shared (2 threads), ILog per-thread green, ICache singleton orange', 'dot: no OnMainThread, no TReportWorker.Report entry',
    'every drawn entry and touch is clickable', 'PC-1 the comparer rejects the table with a row removed', 'PC-2 ShowStatus wraps Synchronize: UiTouches=0, UiMarshalled=2',
    'PC-3 GLastError written inside the TTask lambda: StartBackground writes it, SharedGlobals=2', 'PC-4a --target TQuietWorker draws one entry',
    'PC-4b --target NoSuchThing is refused', 'PC-5 --cap 1: one entry drawn, Hidden=3, csv keeps all 7 rows', 'PC-6 an index without thread code is refused (NO thread code)']);
  TDUnitX.RegisterTestFixture(TDLT4fs18V166Ch2bThreadMapTest);
end.
