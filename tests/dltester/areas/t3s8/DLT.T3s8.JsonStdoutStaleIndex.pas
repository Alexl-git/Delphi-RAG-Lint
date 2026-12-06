unit DLT.T3s8.JsonStdoutStaleIndex;

/// <summary>Twin of run_json_stdout_parses_on_stale_index.ps1 (ENG-3): on a STALE index every json-emitting verb's STDOUT is still ONE parseable, non-empty JSON document, and the object envelopes of reverse-calltree, butterfly, callgraph, sql, schema and deps-report carry "stale": true and "stale_files": n (and "stale": false, 0 on a fresh index, so a constant true cannot pass). The staleness note itself must be on STDERR, never on stdout.</summary>
/// <remarks>131 runner checks -> 131 tests, 1:1: 3 controls (a fresh index prints no note; the edited index IS stale, the note on STDERR; and NOT on stdout) plus, for each of the two phases (FRESH, STALE), 23 verbs x 2 (stdout non-empty, stdout parses as ONE document) and 6 envelope verbs x 3 (carries stale + stale_files, stale = expected, stale_files agrees). Ids = the runner's Check texts, prefixed with the phase. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go), stdout and stderr captured apart (the runner redirects them to two files; merging them would be the consumer-side way to produce the reported symptom). The fixture (App.dpr + U1.pas) is written into a scratch folder under the run root; the staleness is a real content change of an indexed member, made 1.1 s after the index so the modification time moves. Category t3s8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_json_stdout_parses_on_stale_index.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s8')]
  TDLT3s8JsonStdoutStaleIndexTest = class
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
    procedure T1JsonStaleCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common;

const
  /// <summary>Wait that makes the edit move the modification time of the indexed file.</summary>
  MTIME_WAIT_MS = 1100;
  CTL_FRESH_NO_NOTE = 'CONTROL: a fresh index prints no staleness note';
  CTL_STALE_ON_STDERR = 'CONTROL: the edited index IS stale -- the note is on STDERR';
  CTL_NOT_ON_STDOUT = 'CONTROL: and NOT on stdout';
  STALE_NOTE = 'changed since this index was built';
  APP_DPR = 'program App;'#10#10'uses'#10'  U1 in ''U1.pas'';'#10#10'begin'#10'  Foo;'#10'end.'#10;
  U1_PAS = 'unit U1;'#10#10'interface'#10#10'type'#10'  /// <summary>A thing.</summary>'#10'  TThing = class'#10'  public'#10'    procedure Run;'#10'  end;'#10#10 +
    'procedure Foo;'#10'procedure Bar;'#10#10'implementation'#10#10'procedure Bar;'#10'begin'#10'end;'#10#10'procedure Foo;'#10'begin'#10'  Bar;'#10'end;'#10#10 +
    'procedure TThing.Run;'#10'begin'#10'  Foo;'#10'end;'#10#10'end.'#10;

type
  /// <summary>One json-emitting verb of the runner's table: Env = the object envelope must carry stale + stale_files.</summary>
  TVerb = record
    Name: string;
    Env: Boolean;
    Args: TArray<string>;
  end;

/// <summary>One table row.</summary>
function V(const pName: string; pEnv: Boolean; const pArgs: array of string): TVerb;
begin
  Result.Name:= pName;
  Result.Env:= pEnv;
  Result.Args:= nil;
  for var A: string in pArgs do
    Result.Args:= Result.Args + [A];
end;

/// <summary>The runner's verb table (every json-emitting verb that reads an index, with arguments that give a real answer on the fixture).</summary>
function Verbs(const pU1: string): TArray<TVerb>;
begin
  Result:= [
    V('reverse-calltree', True, ['reverse-calltree', '--qname', 'U1.Bar', '--format', 'json']),
    V('butterfly', True, ['butterfly', '--qname', 'U1.Foo', '--format', 'json']),
    V('callgraph', True, ['callgraph', '--qname', 'U1.Foo', '--json']),
    V('sql', True, ['sql', '--query', 'SELECT count(*) AS n FROM files', '--json']),
    V('schema', True, ['schema', '--format', 'json']),
    V('deps-report', True, ['deps-report', '--format', 'json']),
    V('hover', False, ['hover', '--qname', 'U1.Foo', '--format', 'json']),
    V('query --name', False, ['query', '--name', 'Foo', '--json']),
    V('find-callers', False, ['query', 'find-callers', '--name', 'Bar', '--json']),
    V('query --text', False, ['query', '--text', 'thing', '--substring', '--json']),
    V('outline', False, ['outline', '--file', pU1, '--format', 'json']),
    V('info', False, ['info', '--json']),
    V('context', False, ['context', '--task', 'modify U1.Foo', '--format', 'json']),
    V('find-callees', False, ['find-callees', '--qname', 'U1.Foo', '--json']),
    V('impact', False, ['impact', '--qname', 'U1.Bar', '--format', 'json']),
    V('call-path', False, ['call-path', '--from', 'U1.Foo', '--to', 'U1.Bar', '--json']),
    V('surface', False, ['surface', '--qname', 'U1.TThing', '--format', 'json']),
    V('usages', False, ['usages', '--name', 'Bar', '--json']),
    V('top', False, ['top', '--json']),
    V('cycles', False, ['cycles', '--format', 'json']),
    V('wiring', False, ['wiring', '--coverage', '--format', 'json']),
    V('lint', False, ['lint', pU1, '--json']),
    V('lint-all', False, ['lint-all', '--json'])];
end;

/// <summary>Check id of the "stdout is non-empty" check.</summary>
function IdNonEmpty(const pPhase, pVerb: string): string;
begin
  Result:= pPhase + ' ' + pVerb + ': stdout is non-empty';
end;

/// <summary>Check id of the "parses as ONE JSON document" check.</summary>
function IdParses(const pPhase, pVerb: string): string;
begin
  Result:= pPhase + ' ' + pVerb + ': stdout parses as ONE JSON document';
end;

/// <summary>Check id of the "envelope carries stale + stale_files" check.</summary>
function IdEnvelope(const pPhase, pVerb: string): string;
begin
  Result:= pPhase + ' ' + pVerb + ': envelope carries stale + stale_files';
end;

/// <summary>Check id of the "stale = expected" check.</summary>
function IdStale(const pPhase, pVerb: string; pExpect: Boolean): string;
begin
  Result:= pPhase + ' ' + pVerb + ': stale = ' + (if pExpect then 'True' else 'False');
end;

/// <summary>Check id of the "stale_files agrees with stale" check.</summary>
function IdFiles(const pPhase, pVerb: string): string;
begin
  Result:= pPhase + ' ' + pVerb + ': stale_files agrees with stale';
end;

/// <summary>The last non-blank line of a text (the runner's stderr detail).</summary>
function LastLine(const pText: string): string;
begin
  Result:= '';
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if Trim(L) <> '' then
      Result:= Trim(L);
end;

/// <summary>Whether stdout is ONE JSON document: it starts with { or [, ends with } or ], and parses (the runner's ConvertFrom-Json on the whole text).</summary>
/// <param name="pText">Raw stdout.</param>
/// <param name="pDoc">The parsed document (caller frees); nil when not one document.</param>
function ParsesAsOneDoc(const pText: string; out pDoc: TJSONValue): Boolean;
begin
  pDoc:= nil;
  var T: string:= Trim(pText);
  Result:= (T <> '') and CharInSet(T[1], ['{', '[']) and CharInSet(T[Length(T)], ['}', ']']);
  if Result then
  begin
    pDoc:= TJSONObject.ParseJSONValue(T, True, False);
    Result:= pDoc <> nil;
  end;
end;

/// <summary>The three envelope checks of one object-envelope verb.</summary>
procedure CheckEnvelope(pRec: TC4Rec; const pPhase, pVerb: string; pDoc: TJSONValue; pExpectStale: Boolean);
begin
  var Obj: TJSONObject:= (if pDoc is TJSONObject then TJSONObject(pDoc) else nil);
  var Stale: TJSONValue:= (if Obj <> nil then Obj.GetValue('stale') else nil);
  var Files: TJSONValue:= (if Obj <> nil then Obj.GetValue('stale_files') else nil);
  var Has: Boolean:= (Stale <> nil) and (Files <> nil);
  pRec.Add(IdEnvelope(pPhase, pVerb), Has, '');
  if not Has then
    Exit;
  var StaleVal: Boolean:= (Stale is TJSONBool) and TJSONBool(Stale).AsBoolean;
  var FilesVal: Int64:= (if Files is TJSONNumber then TJSONNumber(Files).AsInt64 else 0);
  var Got: string:= Format('got stale=%s stale_files=%d', [BoolToStr(StaleVal, True), FilesVal]);
  pRec.Add(IdStale(pPhase, pVerb, pExpectStale), StaleVal = pExpectStale, Got);
  pRec.Add(IdFiles(pPhase, pVerb), (FilesVal > 0) = pExpectStale, 'stale_files=' + IntToStr(FilesVal));
end;

/// <summary>The runner's RunAll: every verb once, two checks each, three more on the envelope verbs.</summary>
procedure RunAll(pRec: TC4Rec; pFx: TC4Fx; const pPhase, pDb, pU1: string; pExpectStale: Boolean);
begin
  for var Vb: TVerb in Verbs(pU1) do
  begin
    var R: TDLProcResult:= TT3.Go(pFx, Vb.Args + ['--db', pDb]);
    var Doc: TJSONValue;
    var Ok: Boolean:= ParsesAsOneDoc(R.StdOut, Doc);
    try
      pRec.Add(IdNonEmpty(pPhase, Vb.Name), Trim(R.StdOut) <> '', Format('exit=%d stderr=%s', [R.ExitCode, LastLine(R.StdErr)]));
      pRec.Add(IdParses(pPhase, Vb.Name), Ok, 'stdout is not one parseable JSON document');
      if Vb.Env and Ok then
        CheckEnvelope(pRec, pPhase, Vb.Name, Doc, pExpectStale);
    finally
      Doc.Free;
    end;
  end;
end;

procedure TDLT3s8JsonStdoutStaleIndexTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s8jsonstale');
  try
    TDirectory.CreateDirectory(Fx.P('_D-RAG'));
    Fx.Put('App.dpr', APP_DPR);
    Fx.Put('U1.pas', U1_PAS);
    var U1: string:= Fx.P('U1.pas');
    var Db: string:= Fx.P('_D-RAG\App.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('App.dpr'), '--db', Db]);
    Assert.IsTrue(TFile.Exists(Db), 'the fixture index produced no DB (the runner stops with FATAL here)');

    // ---- fresh: the envelope must say NOT stale (so a constant true cannot pass)
    var Fresh: TDLProcResult:= TT3.Go(Fx, ['reverse-calltree', '--qname', 'U1.Bar', '--format', 'json', '--db', Db]);
    FRec.Add(CTL_FRESH_NO_NOTE, not C4Rx(Fresh.StdErr, STALE_NOTE), Fresh.StdErr);
    RunAll(FRec, Fx, 'FRESH', Db, U1, False);

    // ---- make it stale: a real CONTENT change to an indexed member
    Sleep(MTIME_WAIT_MS);
    TFile.AppendAllText(U1, '{ edited after indexing }'#13#10, TEncoding.ASCII);
    var Stale: TDLProcResult:= TT3.Go(Fx, ['reverse-calltree', '--qname', 'U1.Bar', '--format', 'json', '--db', Db]);
    FRec.Add(CTL_STALE_ON_STDERR, C4Rx(Stale.StdErr, STALE_NOTE), 'if this fails the fixture never went stale and every stale assertion proves nothing');
    FRec.Add(CTL_NOT_ON_STDOUT, not C4Rx(Stale.StdOut, 'drag-lint: note'), Stale.StdOut);
    RunAll(FRec, Fx, 'STALE', Db, U1, True);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s8JsonStdoutStaleIndexTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s8JsonStdoutStaleIndexTest.T1JsonStaleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The 131 check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= [CTL_FRESH_NO_NOTE];
  for var Ph: Integer:= 0 to 1 do
  begin
    var Phase: string:= (if Ph = 0 then 'FRESH' else 'STALE');
    if Ph = 1 then
      Result:= Result + [CTL_STALE_ON_STDERR, CTL_NOT_ON_STDOUT];
    for var Vb: TVerb in Verbs('') do
    begin
      Result:= Result + [IdNonEmpty(Phase, Vb.Name), IdParses(Phase, Vb.Name)];
      if Vb.Env then
        Result:= Result + [IdEnvelope(Phase, Vb.Name), IdStale(Phase, Vb.Name, Ph = 1), IdFiles(Phase, Vb.Name)];
    end;
  end;
end;

initialization
  TC4Registry.Add('T1JsonStaleCheck', AllIds);  // dl:ok heavy-initialization@214d -- REVIEWED 2026-12-06 DTEST3: initialization only builds the list of check ids from a constant verb table (the database hit is the sql verb name); no I/O
  TDUnitX.RegisterTestFixture(TDLT3s8JsonStdoutStaleIndexTest);

end.
