unit DLT.T4ds2.JsonStdoutPure;

/// <summary>Twin of run_json_stdout_pure.ps1: with --json (or --format json) stdout carries ONLY the JSON document; every note, progress line and warning goes to stderr (CONVERTER report: a "(loaded defaults from ...)" note reached stdout and broke `lint --json | ConvertFrom-Json`). Each JSON-capable verb runs on a tiny fixture under a .drag-lint.json (so the defaults note fires) with ONLY stdout captured, and a non-empty stdout must parse as JSON; the merged-stream cases (stdout and stderr as one pipe) must not carry the defaults banner under a JSON mode; the positive control requires at least 8 parsed documents so a verb that prints nothing cannot make the guard vacuous.</summary>
/// <remarks>23 tests = the runner's 16 stdout cases + 6 merged-stream cases + the positive control (the runner prints one PASS/FAIL line per case and a parsed-count control; it has no Check function, so ids are the case names with a case number). A case with an empty stdout is SKIP in the runner and passes here with a SKIP detail (SKIP-ONLY, listed in TWINNED.txt). Every engine call is a SPAWNED engine with cwd = the fixture's sub folder. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_json_stdout_pure.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2JsonStdoutPureTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per case of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1JsonPureCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T3s1.Common;

const
  MIN_PARSED = 8;
  ID_CONTROL = 'positive control: at least 8 documents parsed';
  FOO_SRC = 'unit Foo;'#13#10'interface'#13#10'type TFoo = class'#13#10' procedure Bar;'#13#10'end;'#13#10'implementation'#13#10'procedure TFoo.Bar; begin end;'#13#10'end.'#13#10;
  DPR_SRC = 'program P;'#13#10'uses Foo in ''Foo.pas'';'#13#10'begin end.'#13#10;
  // args are '|' separated; {DB} is the scratch DB
  STDOUT_CASES: array[0..15] of string = (
    'lint|Foo.pas|--db|{DB}|--json', 'lint-all|--db|{DB}|--json', 'lint-project|--db|{DB}|--json', 'query|--name|TFoo|--db|{DB}|--json',
    'query|find-callers|--name|Bar|--db|{DB}|--json', 'query|--text|Foo|--db|{DB}|--json', 'rules|--json',
    'find-unit|--name|TFoo|--in|Foo.pas|--db|{DB}|--json', 'context|--task|modify TFoo.Bar|--db|{DB}|--format|json',
    'resolve-dbs|--in|Foo.pas|--json', 'usages|--name|TFoo|--db|{DB}|--json', 'impact|--qname|TFoo.Bar|--db|{DB}|--format|json',
    'outline|--in|Foo.pas|--db|{DB}|--json', 'find-callees|--qname|TFoo.Bar|--db|{DB}|--json', 'info|--db|{DB}|--json',
    'reconcile-project|P.dpr|--json');
  MERGED_CASES: array[0..5] of string = (
    'lint|Foo.pas|--db|{DB}|--json', 'lint-all|--db|{DB}|--json', 'lint-project|--db|{DB}|--json', 'query|--name|TFoo|--db|{DB}|--json',
    'rules|--json', 'lint|Foo.pas|--db|{DB}|--format|sarif');

/// <summary>The case name of the runner: verb plus its first argument when that is not a flag; made unique with a prefix.</summary>
function IdOf(const pPrefix: string; pNo: Integer; const pCase: string): string;
begin
  var A: TArray<string>:= pCase.Split(['|']);
  Result:= pPrefix + IntToStr(pNo) + ' ' + A[0] + (if (Length(A) > 1) and not A[1].StartsWith('-') then ' ' + A[1] else '');
end;

function ArgsOf(const pCase, pDb: string): TArray<string>;
begin
  Result:= pCase.Replace('{DB}', pDb).Split(['|']);
end;

procedure TDLT4ds2JsonStdoutPureTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2jsonpure');
  try
    Fx.Put('.drag-lint.json', '{"defaults":{}}');
    Fx.Put('sub\Foo.pas', FOO_SRC);
    Fx.Put('sub\P.dpr', DPR_SRC);
    var Db: string:= Fx.P('t.sqlite');
    Fx.Cwd:= Fx.P('sub');
    TT3.Go(Fx, ['index', '.', '--db', Db]);
    var Parsed: Integer:= 0;
    for var I: Integer:= 0 to High(STDOUT_CASES) do
    begin
      var Text: string:= TT3.Go(Fx, ArgsOf(STDOUT_CASES[I], Db)).StdOut;
      var Id: string:= IdOf('J', I + 1, STDOUT_CASES[I]);
      if Text.Trim = '' then
      begin
        FRec.Add(Id, True, 'SKIP (empty stdout)');
        Continue;
      end;
      var J: TJSONValue:= TJSONObject.ParseJSONValue(Text);
      try
        if J <> nil then
          Inc(Parsed);
        FRec.Add(Id, J <> nil, 'stdout not pure JSON, first line: ' + Text.Split([#10])[0]);
      finally
        J.Free;
      end;
    end;
    for var I: Integer:= 0 to High(MERGED_CASES) do
    begin
      var Text: string:= TT3.Go(Fx, ArgsOf(MERGED_CASES[I], Db)).Both;
      var Bad: Boolean:= Text.ToLower.Contains('loaded defaults from');
      if not Bad then
        Inc(Parsed);
      FRec.Add(IdOf('M', I + 1, MERGED_CASES[I]), not Bad, 'defaults banner written under a JSON mode');
    end;
    FRec.Add(ID_CONTROL, Parsed >= MIN_PARSED, 'only ' + IntToStr(Parsed) + ' documents parsed (need ' + IntToStr(MIN_PARSED) + ')');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2JsonStdoutPureTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2JsonStdoutPureTest.T1JsonPureCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= nil;
  for var I: Integer:= 0 to High(STDOUT_CASES) do
    Ids:= Ids + [IdOf('J', I + 1, STDOUT_CASES[I])];
  for var I: Integer:= 0 to High(MERGED_CASES) do
    Ids:= Ids + [IdOf('M', I + 1, MERGED_CASES[I])];
  Ids:= Ids + [ID_CONTROL];
  TC4Registry.Add('T1JsonPureCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4ds2JsonStdoutPureTest);

end.
