unit DLT.T2o1.EmitInplace;

/// <summary>Twin of run_v161_EMIT_inplace.ps1 (1.61 E4, lane EMIT): the in-place emit writes only what changed. Three edits of uMain.pas are re-indexed IN PLACE from a base copy and compared with a FRESH index of the same edited tree (an id-free dump of symbols and the four fact tables must be equal), and the calls-stage line "in-place emit: W symbol row(s) rewritten, U unchanged; X ext-fact row(s) written, V unchanged" must show W = 0 and X = 0 for a trailing comment (S1) and W > 0, X > 0 when every position moves (S2); S3 removes a loop, a literal call and an out parameter so stale fact rows must go.</summary>
/// <remarks>Same checks and expectations as the runner; the runner's per-table check names carry the row count, the twin's do not. The two units are the runner's here-strings (uData.pas, the uMain.pas base text), kept verbatim as tests\dltester\areas\t2o1\fixtures\emit_*.txt. The engine runs in-process (TDLEngine), stdout and stderr merged as the runner's 2&gt;&amp;1; DRAGLINT_RULE_CACHE=0 is set for the whole run. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_EMIT_inplace.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1EmitInplaceTest = class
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
    procedure O1EmitInplaceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Engine,
  DLT.Paths;

const
  EmitRx = 'in-place emit: (\d+) symbol row\(s\) rewritten, (\d+) unchanged; (\d+) ext-fact row\(s\) written, (\d+) unchanged';
  TableNames: array[0..4] of string = ('symbols', 'symbol_extras', 'ds_field_accesses', 'loop_facts', 'call_literal_args');
  Dumps: array[0..4] of string = (
    'SELECT f.path, s.kind, s.qualified_name, s.signature, s.modifiers, s.section, s.heritage, s.is_virtual, ' +
      's.is_helper, s.start_line, s.start_col, s.end_line, s.end_col, s.impl_start_line, s.impl_end_line, ' +
      's.prop_access, s.directives, s.vis_explicit, s.generic_params, s.is_class_method, s.inc_variant, ' +
      'p.qualified_name AS parent FROM symbols s JOIN files f ON f.id = s.file_id ' +
      'LEFT JOIN symbols p ON p.id = s.parent_id',
    'SELECT f.path, s.qualified_name, s.kind, s.start_line, s.start_col, x.noreturn, x.variant_part, ' +
      'x.variant_tag, x.param_mode, x.param_index FROM symbol_extras x JOIN files f ON f.id = x.file_id ' +
      'JOIN symbols s ON s.id = x.symbol_id',
    'SELECT f.path, s.qualified_name AS owner, t.ordinal, t.mode, t.line, t.col, t.shape, ' +
      't.dataset_text, t.field_text, t.field_name, t.name_kind, t.name_text, t.accessor, t.root_kind, ' +
      't.root_name, t.root_index, t.with_ctx, t.rhs_start_line, t.rhs_start_col, t.rhs_end_line, ' +
      't.rhs_end_col, t.stmt_line, t.stmt_col FROM ds_field_accesses t JOIN files f ON f.id = t.file_id ' +
      'LEFT JOIN symbols s ON s.id = t.symbol_id',
    'SELECT f.path, s.qualified_name AS owner, t.ordinal, t.parent, t.kind, t.start_line, t.start_col, ' +
      't.end_line, t.end_col, t.cond_start_line, t.cond_start_col, t.cond_end_line, t.cond_end_col ' +
      'FROM loop_facts t JOIN files f ON f.id = t.file_id LEFT JOIN symbols s ON s.id = t.symbol_id',
    'SELECT f.path, s.qualified_name AS owner, t.ordinal, t.call_line, t.call_col, t.callee_name, ' +
      't.receiver_text, t.arg_index, t.arg_count, t.lit_line, t.lit_col, t.lit_kind, t.value ' +
      'FROM call_literal_args t JOIN files f ON f.id = t.file_id LEFT JOIN symbols s ON s.id = t.symbol_id');

/// <summary>Index of a table name in the dump list.</summary>
function TableIdx(const pName: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(TableNames) do
    if TableNames[I] = pName then
      Exit(I);
end;

/// <summary>Runs one engine verb; stdout and stderr merged.</summary>
function Eng(pFx: TC4Fx; const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, pFx.Work);
end;

/// <summary>One sorted text line per dump row; `sql --json` rows are positional arrays.</summary>
function GetDump(pFx: TC4Fx; const pDb: string; pTable: Integer): TArray<string>;
begin
  Result:= nil;
  if (pTable < 0) or (pTable > High(Dumps)) then
    Exit;
  var R: TDLRunResult:= Eng(pFx, ['sql', '--query', Dumps[pTable], '--db', pDb, '--json', '--limit', '0']);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    var Rows: TJSONValue:= (if J = nil then nil else J.FindValue('rows'));
    if Rows is TJSONArray then
      for var Row: TJSONValue in TJSONArray(Rows) do
      begin
        var Line: string:= '';
        if Row is TJSONArray then
          for var C: TJSONValue in TJSONArray(Row) do
            Line:= Line + (if Line = '' then '' else '|') + (if C is TJSONNull then '<null>' else C.Value);
        Result:= Result + [Line];
      end;
  finally
    J.Free;
  end;
  TArray.Sort<string>(Result);
end;

/// <summary>Whether two sorted dumps are equal; the first difference as detail.</summary>
function SameDump(const pA, pB: TArray<string>; out pDetail: string): Boolean;
begin
  pDetail:= '';
  Result:= Length(pA) = Length(pB);
  var I: Integer:= 0;
  while (I <= High(pA)) and (I <= High(pB)) and (pDetail = '') do
  begin
    if pA[I] <> pB[I] then
    begin
      Result:= False;
      pDetail:= '< ' + pA[I] + #10'> ' + pB[I];
    end;
    Inc(I);
  end;
  if pDetail = '' then
    pDetail:= 'rows ' + IntToStr(Length(pA)) + ' / ' + IntToStr(Length(pB));
end;

/// <summary>Deletes a SQLite DB with its wal and shm files.</summary>
procedure RemoveDb(const pDb: string);
begin
  for var S: string in ['', '-wal', '-shm'] do
    DeleteFile(PChar(pDb + S));  // dl:ok ignored-must-use-result@4c8c -- REVIEWED 2026-12-04 DTEST2o: a missing -wal / -shm file is the normal case; a leftover file would make the in-place equality checks fail loudly
end;

/// <summary>Records one "<table> in place = fresh" check per dump table.</summary>
procedure CompareContent(pRec: TC4Rec; pFx: TC4Fx; const pLabel, pIp, pFr: string);
begin
  for var T: Integer:= 0 to High(TableNames) do
  begin
    var Detail: string;
    var Ok: Boolean:= SameDump(GetDump(pFx, pIp, T), GetDump(pFx, pFr, T), Detail);
    pRec.Add(pLabel + ' ' + TableNames[T] + ' in place = fresh', Ok, Detail);
  end;
end;

/// <summary>The S3 edit: a loop, a literal call and an out parameter removed.</summary>
function Scenario3(const pMain: string): string;
begin
  Result:= TRegEx.Replace(pMain, '  while N > 0 do\r?\n    Dec\(N\);\r?\n', '');
  Result:= TRegEx.Replace(Result, '  if FStore\.Peek\(42, S\) then\r?\n    Fail\(''peeked''\);\r?\n', '');
  Result:= TRegEx.Replace(Result, '; out AName: string\)', ')');
  Result:= TRegEx.Replace(Result, '  AName:= ''each'';\r?\n', '');
end;

procedure TDLT2o1EmitInplaceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2oemit');
  SetEnvironmentVariable('DRAGLINT_RULE_CACHE', '0');
  try
    var Fix: string:= 'tests\dltester\areas\t2o1\fixtures\';
    Fx.Put('src\uData.pas', TFile.ReadAllText(TDLPaths.Repo(Fix + 'emit_1.txt'), TEncoding.ASCII));
    var MainText: string:= TFile.ReadAllText(TDLPaths.Repo(Fix + 'emit_2.txt'), TEncoding.ASCII);
    Fx.Put('src\uMain.pas', MainText);
    var Src: string:= Fx.P('src');
    var BaseDb: string:= Fx.P('base.sqlite');
    var O: TDLRunResult:= Eng(Fx, ['index', Src, '--db', BaseDb]);
    FRec.Add('base index exits 0', O.ExitCode = 0, O.Both);
    for var T: string in ['symbol_extras', 'ds_field_accesses', 'loop_facts', 'call_literal_args'] do
    begin
      var N: Integer:= Length(GetDump(Fx, BaseDb, TableIdx(T)));
      FRec.Add('fixture emits ' + T + ' rows', N > 0, 'the fixture no longer exercises this table (' + IntToStr(N) + ')');
    end;

    var Ids: TArray<string>:= ['S1', 'S2', 'S3'];
    var Texts: TArray<string>:= [MainText + '{ trailing comment }'#10, #10 + MainText, Scenario3(MainText)];
    for var K: Integer:= 0 to High(Ids) do
    begin
      var Id: string:= Ids[K];
      Fx.Put('src\uMain.pas', Texts[K]);
      var Ip: string:= Fx.P(Id + '-inplace.sqlite');
      var Fr: string:= Fx.P(Id + '-fresh.sqlite');
      RemoveDb(Ip);
      RemoveDb(Fr);
      TFile.Copy(BaseDb, Ip, True);
      var Log: TDLRunResult:= Eng(Fx, ['index', Src, '--db', Ip]);
      FRec.Add(Id + ' in-place index exits 0', Log.ExitCode = 0, Log.Both);
      Eng(Fx, ['index', Src, '--db', Fr]);
      CompareContent(FRec, Fx, Id, Ip, Fr);
      var M: TMatch:= TRegEx.Match(Log.Both, EmitRx);
      FRec.Add(Id + ' prints the in-place emit line', M.Success, 'line absent: kept rows are rewritten blind (RED before 1.61)');
      var W: Integer:= 0;
      var U: Integer:= 0;
      var X: Integer:= 0;
      var V: Integer:= 0;
      if M.Success then
      begin
        W:= StrToInt(M.Groups[1].Value);
        U:= StrToInt(M.Groups[2].Value);
        X:= StrToInt(M.Groups[3].Value);
        V:= StrToInt(M.Groups[4].Value);
      end;
      if Id = 'S1' then
      begin
        FRec.Add('S1 no symbol row rewritten, some unchanged', M.Success and (W = 0) and (U > 0), M.Value);
        FRec.Add('S1 no ext-fact row written, some unchanged', M.Success and (X = 0) and (V > 0), M.Value);
      end
      else if Id = 'S2' then
      begin
        FRec.Add('S2 moved symbols are rewritten', M.Success and (W > 0), M.Value);
        FRec.Add('S2 moved fact rows are written', M.Success and (X > 0), M.Value);
      end;
      Fx.Put('src\uMain.pas', MainText);
    end;
  finally
    SetEnvironmentVariable('DRAGLINT_RULE_CACHE', nil);
    Fx.Free;
  end;
end;

procedure TDLT2o1EmitInplaceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1EmitInplaceTest.O1EmitInplaceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The ids of the checks of one scenario in order.</summary>
function ScenarioIds(const pId: string): TArray<string>;
begin
  Result:= [pId + ' in-place index exits 0'];
  for var T: string in TableNames do
    Result:= Result + [pId + ' ' + T + ' in place = fresh'];
  Result:= Result + [pId + ' prints the in-place emit line'];
end;

/// <summary>The ids of every check in order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['base index exits 0', 'fixture emits symbol_extras rows', 'fixture emits ds_field_accesses rows', 'fixture emits loop_facts rows', 'fixture emits call_literal_args rows'];
  Result:= Result + ScenarioIds('S1') + ['S1 no symbol row rewritten, some unchanged', 'S1 no ext-fact row written, some unchanged'];
  Result:= Result + ScenarioIds('S2') + ['S2 moved symbols are rewritten', 'S2 moved fact rows are written'] + ScenarioIds('S3');
end;

initialization
  TC4Registry.Add('O1EmitInplaceCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT2o1EmitInplaceTest);

end.
