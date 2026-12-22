unit DLT.V230tsfacts23.Facts;

/// <summary>2.3 TSFACTS23: effect facts for two gap families of the purity analysis. A call to a read-only
/// tree-sitter C import (the ts_node_* family, which takes its node by value) and TMonitor.Enter / TMonitor.Exit
/// (non-observable synchronisation) no longer score an unbound '?', so side-effect-in-short-circuit stays silent on a
/// routine that only does that. Controls: a mutating import (ts_tree_cursor_goto_next_sibling, ts_parser_parse),
/// a monitor-guarded routine that also writes a global, and an unrelated unbound call still fire.</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none. Line numbers are found in the fixture
/// text. The runs happen once, in the fixture set-up; category v230tsfacts23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The read-only import and TMonitor facts of side-effect-in-short-circuit, with controls.</summary>
  [TestFixture]
  [Category('v230tsfacts23')]
  TDLTV230tsfacts23FactsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs the rule once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V230tsfacts23Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  { One memo routine per case: the early exit tests the cache key, the miss path runs the case body. }
  TF_NAMES: array[0..6] of string = ('ReadsNode', 'ReadsChild', 'MutatesCursor', 'ParsesTree', 'Locked',
    'LockedPlusGlobal', 'OtherUnbound');
  TF_BODIES: array[0..6] of string = (
    '  GV#:= ts_node_child_count(AKey) > 0;'#10,
    '  GV#:= ts_node_is_null(ts_node_named_child(AKey, 1));'#10,
    '  GV#:= ts_tree_cursor_goto_next_sibling(AKey);'#10,
    '  GV#:= ts_parser_parse(AKey, nil, nil) <> nil;'#10,
    '  TMonitor.Enter(GLock);'#10'  try'#10'    GV#:= AKey > 7;'#10'  finally'#10'    TMonitor.Exit(GLock);'#10'  end;'#10,
    '  TMonitor.Enter(GLock);'#10'  try'#10'    GOther:= AKey;'#10'    GV#:= AKey > 7;'#10'  finally'#10'    TMonitor.Exit(GLock);'#10'  end;'#10,
    '  GV#:= SomethingElse(AKey) > 0;'#10);

function BuildSource: string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit TfFx;'#10#10'interface'#10#10);
    for var N: string in TF_NAMES do
      Sb.Append('function ').Append(N).Append('(AKey: Integer): Boolean;'#10);
    Sb.Append('procedure Run(AKey: Integer);'#10#10'implementation'#10#10'var'#10'  GLock: TObject;'#10'  GOther: Integer;'#10);
    for var I: Integer:= 0 to High(TF_NAMES) do
      Sb.Append('  GK').Append(I).Append(': Integer;'#10'  GV').Append(I).Append(': Boolean;'#10);
    Sb.Append(#10);
    for var I: Integer:= 0 to High(TF_NAMES) do
    begin
      Sb.Append('function ').Append(TF_NAMES[I]).Append('(AKey: Integer): Boolean;'#10'begin'#10);
      Sb.Append('  if GK').Append(I).Append(' = AKey then Exit(GV').Append(I).Append(');'#10);
      Sb.Append(TF_BODIES[I].Replace('#', IntToStr(I)));
      Sb.Append('  GK').Append(I).Append(':= AKey;'#10'  Result:= GV').Append(I).Append(';'#10'end;'#10#10);
    end;
    Sb.Append('procedure Run(AKey: Integer);'#10'begin'#10);
    for var N: string in TF_NAMES do
      Sb.Append('  if (AKey > 0) and ').Append(N).Append('(AKey) then Exit;'#10);
    Sb.Append('end;'#10#10'end.'#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

/// <summary>The finding lines of pRule in pOut, as ',n,m,' (a line number per finding).</summary>
function HitLines(const pOut, pRule: string): string;
begin
  var Rx: TRegEx:= TRegEx.Create('\((\d+),\d+\):|:(\d+):\d+\s+\[');
  var Sb: TStringBuilder:= TStringBuilder.Create(',');
  try
    for var L: string in pOut.Split([#10]) do
      if L.Contains(pRule) then
      begin
        var M: TMatch:= Rx.Match(L);
        if M.Success then
          for var G: Integer:= 1 to M.Groups.Count - 1 do
            Sb.Append(M.Groups[G].Value);
        Sb.Append(',');
      end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

procedure TDLTV230tsfacts23FactsTest.SetupFixture;
const
  CRule = 'side-effect-in-short-circuit';
  COutHead = 600; { characters of the lint output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230tsfacts23');
  try
    Fx.Put('src\TfFx.pas', BuildSource);
    var Db: string:= Fx.P('tf.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Src: TArray<string>:= Fx.Text('src\TfFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CRule]);
    var Hits: string:= HitLines(Lint.Out, CRule);
    var Cases: TArray<TArray<string>>:= [
      ['ts_node_read_silent', 'and ReadsNode(AKey)', '0', 'ReadsNode (ts_node_child_count only)'],
      ['ts_node_chain_silent', 'and ReadsChild(AKey)', '0', 'ReadsChild (ts_node_named_child + ts_node_is_null)'],
      ['ts_mutating_cursor_fires', 'and MutatesCursor(AKey)', '1', 'MutatesCursor (ts_tree_cursor_goto_next_sibling mutates)'],
      ['ts_parser_parse_fires', 'and ParsesTree(AKey)', '1', 'ParsesTree (ts_parser_parse allocates / mutates)'],
      ['tmonitor_sync_silent', 'and Locked(AKey)', '0', 'Locked (TMonitor.Enter / Exit only)'],
      ['tmonitor_plus_global_fires', 'and LockedPlusGlobal(AKey)', '1', 'LockedPlusGlobal (lock + a GOther write)'],
      ['other_unbound_fires', 'and OtherUnbound(AKey)', '1', 'OtherUnbound (an unrelated unbound call keeps its gap)']];
    for var C: TArray<string> in Cases do
    begin
      var Ln: Integer:= LineOf(Src, C[1]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      FRec.Add(C[0], Hit = (C[2] = '1'), C[3] + (if Hit then ' flagged' else ' not flagged') + ' (line ' +
        IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230tsfacts23FactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230tsfacts23FactsTest.V230tsfacts23Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V230tsfacts23Check', ['index', 'ts_node_read_silent', 'ts_node_chain_silent',
    'ts_mutating_cursor_fires', 'ts_parser_parse_fires', 'tmonitor_sync_silent', 'tmonitor_plus_global_fires',
    'other_unbound_fires']);
  TDUnitX.RegisterTestFixture(TDLTV230tsfacts23FactsTest);

end.
