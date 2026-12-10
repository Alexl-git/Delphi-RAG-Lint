unit DLT.T4as5.V152Taintdedup;

/// <summary>Twin of run_v152_TAINTDEDUP.ps1 (1.52 lane TAINTDEDUP): the taint rules report ONE finding per sink site (4 sources / 4 paths at line 27, 1 source / 2 paths at line 35), the message names the shortest path and the "(N sources, M paths)" summary, --json `paths` keeps every path source-first / sink-last, `lint FILE --db` agrees, and a dl:ok marker stamped by `rules disable --scope line` suppresses both merged findings and is neither stale nor unused.</summary>
/// <remarks>Same 18 checks as the runner, in the runner's order (a check the runner skips when its finding is missing is recorded as failed here: the count check before it is red in the runner too); every engine call is spawned with an empty config. The fixture is tests\lint-project\taint-dedup\uDedup.pas. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_TAINTDEDUP.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V152TaintdedupTest = class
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
    procedure T5TaintdedupCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T4as5.Common;

const
  SINK_LINE = 27;
  SINK_TWO = 35;
  FIXTURE = 'tests\lint-project\taint-dedup\uDedup.pas';

// A text member of a JSON object; empty when absent.
function Txt(pJ: TJSONValue; const pName: string): string;
begin
  Result:= '';
  var V: TJSONValue:= nil;
  if pJ <> nil then
    V:= pJ.FindValue(pName);
  if V <> nil then
    Result:= V.Value;
end;

// The array member of a JSON object; nil when absent or not an array.
function Arr(pJ: TJSONValue; const pName: string): TJSONArray;
begin
  Result:= nil;
  if pJ <> nil then
    Result:= pJ.FindValue(pName) as TJSONArray;
end;

// The findings of an engine answer whose rule starts with a prefix and, when pLine > 0, sit on that line.
function Pick(pAll: TJSONValue; const pPrefix: string; pLine: Integer): TArray<TJSONValue>;
begin
  Result:= nil;
  if pAll is TJSONArray then
    for var E: TJSONValue in TJSONArray(pAll) do
      if Txt(E, 'rule').StartsWith(pPrefix, True) and ((pLine <= 0) or (StrToIntDef(Txt(E, 'start_line'), -1) = pLine)) then
        Result:= Result + [E];
end;

// Number of items of a JSON array member, 0 when absent.
function CountOf(pJ: TJSONValue; const pName: string): Integer;
begin
  Result:= 0;
  var A: TJSONArray:= Arr(pJ, pName);
  if A <> nil then
    Result:= A.Count;
end;

// Whether a path (array of {line, note}) has a step whose note matches a pattern.
function PathHasNote(pPath: TJSONValue; const pPattern: string): Boolean;
begin
  Result:= False;
  if pPath is TJSONArray then
    for var Step: TJSONValue in TJSONArray(pPath) do
      if TT45.Rx(Txt(Step, 'note'), pPattern) then
        Exit(True);
end;

procedure TDLT4as5V152TaintdedupTest.SetupFixture;
const
  NOFIND = 'no finding at the sink';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5taintdedup');
  var All, One, MAll: TJSONValue;
  All:= nil;
  One:= nil;
  MAll:= nil;
  try
    Fx.Put('empty.json', '{}');
    var Cfg: string:= Fx.P('empty.json');
    // 1: one finding per sink site
    TTwinKit.CopyOne(Fx, FIXTURE, 'a');
    var Db: string:= Fx.P('a.sqlite');
    TT45.Go(Fx, ['index', Fx.P('a'), '--db', Db]);
    All:= TT45.Json(TT45.Go(Fx, ['lint-all', '--db', Db, '--json', '--quiet', '--config', Cfg]).StdOut);
    var F: TArray<TJSONValue>:= Pick(All, 'taint-', 0);
    var At: TArray<TJSONValue>:= nil;
    var Two: TArray<TJSONValue>:= nil;
    for var E: TJSONValue in F do
      if SameText(Txt(E, 'rule'), 'taint-command-injection') then
      begin
        if Txt(E, 'start_line') = IntToStr(SINK_LINE) then
          At:= At + [E];
        if Txt(E, 'start_line') = IntToStr(SINK_TWO) then
          Two:= Two + [E];
      end;
    FRec.Add('exactly one taint-command-injection finding at uDedup.pas:27', Length(At) = 1, 'got ' + IntToStr(Length(At)));
    FRec.Add('exactly one taint-command-injection finding at uDedup.pas:35', Length(Two) = 1, 'got ' + IntToStr(Length(Two)));
    FRec.Add('two taint findings in the fixture, one per sink', Length(F) = 2, 'got ' + IntToStr(Length(F)) + ' total');
    if Length(Two) >= 1 then
    begin
      FRec.Add('SpawnTwo: message summarises 1 source, 2 paths', TT45.Rx(Txt(Two[0], 'message'), '\(1 source, 2 paths\)'), Txt(Two[0], 'message'));
      FRec.Add('SpawnTwo: --json paths keeps both paths (arg 0 and arg 1 via Wrap)', CountOf(Two[0], 'paths') = 2, 'got ' + IntToStr(CountOf(Two[0], 'paths')));
      var ViaWrap: Integer:= 0;
      if Arr(Two[0], 'paths') <> nil then
        for var P: TJSONValue in Arr(Two[0], 'paths') do
          if PathHasNote(P, 'through Wrap') then
            Inc(ViaWrap);
      FRec.Add('SpawnTwo: one listed path crosses Wrap', ViaWrap >= 1, '');
    end
    else
      for var Id: string in ['SpawnTwo: message summarises 1 source, 2 paths', 'SpawnTwo: --json paths keeps both paths (arg 0 and arg 1 via Wrap)', 'SpawnTwo: one listed path crosses Wrap'] do
        FRec.Add(Id, False, NOFIND);
    if Length(At) >= 1 then
    begin
      var M: TJSONValue:= At[0];
      var Msg: string:= Txt(M, 'message');
      FRec.Add('message summarises 4 sources, 4 paths', TT45.Rx(Msg, '\(4 sources, 4 paths\)'), Msg);
      FRec.Add('message names the shortest path (source ParamStr, sink CreateProcess)', TT45.Rx(Msg, 'CreateProcess from ParamStr'), Msg);
      FRec.Add('message drops the old "+N more paths" tail', not TT45.Rx(Msg, 'more paths'), Msg);
      var Paths: TJSONArray:= Arr(M, 'paths');
      var NPaths: Integer:= CountOf(M, 'paths');
      FRec.Add('--json paths keeps all 4 paths', NPaths = 4, 'got ' + IntToStr(NPaths));  // dl:ok magic-literal@b11a -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
      var Bad: Integer:= 0;
      var SrcLines: TList<string>:= TList<string>.Create;
      var Lens: TList<Integer>:= TList<Integer>.Create;
      try
        if Paths <> nil then
          for var P: TJSONValue in Paths do
          begin
            var Steps: TJSONArray:= P as TJSONArray;
            if (Steps = nil) or (Steps.Count = 0) then
            begin
              Inc(Bad);
              Continue;
            end;
            if not TT45.Rx(Txt(Steps.Items[0], 'note'), '^source ') or not TT45.Rx(Txt(Steps.Items[Steps.Count - 1], 'note'), '^sink ') then
              Inc(Bad);
            if not SrcLines.Contains(Txt(Steps.Items[0], 'line')) then
              SrcLines.Add(Txt(Steps.Items[0], 'line'));
            Lens.Add(Steps.Count);
          end;
        FRec.Add('every listed path runs source first, sink last', Bad = 0, IntToStr(Bad) + ' malformed');
        FRec.Add('the paths name 4 distinct source sites', SrcLines.Count = 4, 'lines: ' + string.Join(',', SrcLines.ToArray));  // dl:ok magic-literal@5e28 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
        var MinLen: Integer:= MaxInt;
        for var L: Integer in Lens do
          if L < MinLen then
            MinLen:= L;
        FRec.Add('path = paths[0], the shortest', (Lens.Count > 0) and (CountOf(M, 'path') = Lens[0]) and (Lens[0] = MinLen),
          'path ' + IntToStr(CountOf(M, 'path')) + ', min ' + IntToStr(MinLen));
      finally
        Lens.Free;
        SrcLines.Free;
      end;
    end
    else
      for var Id: string in ['message summarises 4 sources, 4 paths', 'message names the shortest path (source ParamStr, sink CreateProcess)', 'message drops the old "+N more paths" tail',
        '--json paths keeps all 4 paths', 'every listed path runs source first, sink last', 'the paths name 4 distinct source sites', 'path = paths[0], the shortest'] do
        FRec.Add(Id, False, NOFIND);
    // 2: lint FILE --db agrees
    One:= TT45.Json(TT45.Go(Fx, ['lint', Fx.P('a\uDedup.pas'), '--db', Db, '--json', '--config', Cfg]).StdOut);
    var OneF: TArray<TJSONValue>:= Pick(One, 'taint-', SINK_LINE);
    FRec.Add('lint <file> --db: one finding at :27 too', Length(OneF) = 1, 'got ' + IntToStr(Length(Pick(One, 'taint-', 0))));
    // 3: a review marker on each sink line still suppresses the merged finding
    TTwinKit.CopyOne(Fx, FIXTURE, 'm');
    var MkUnit: string:= Fx.P('m\uDedup.pas');
    for var Ln: Integer in [SINK_TWO, SINK_LINE] do
      TT45.Go(Fx, ['rules', 'disable', '--rule', 'taint-command-injection', '--scope', 'line', '--in', MkUnit, '--line', IntToStr(Ln), '--reason', 'TAINTDEDUP marker check']);
    var Stamped: string:= TFile.ReadAllText(MkUnit, TEncoding.ASCII);
    FRec.Add('marker stamped on the sink line', TRegEx.Matches(Stamped, 'dl:' + 'ok taint-command-injection', [roIgnoreCase]).Count = 2, 'no marker written');
    var MDb: string:= Fx.P('m.sqlite');
    TT45.Go(Fx, ['index', Fx.P('m'), '--db', MDb]);
    MAll:= TT45.Json(TT45.Go(Fx, ['lint-all', '--db', MDb, '--json', '--quiet', '--config', Cfg, '--enable', 'review-marker-stale,review-marker-unused']).StdOut);
    FRec.Add('markers suppress both merged findings', Length(Pick(MAll, 'taint-', 0)) = 0, 'got ' + IntToStr(Length(Pick(MAll, 'taint-', 0))));
    var Mr: TArray<TJSONValue>:= Pick(MAll, 'review-marker-', 0);
    var MrText: string:= '';
    for var E: TJSONValue in Mr do
      MrText:= MrText + (if MrText = '' then '' else ' | ') + Txt(E, 'rule') + ':' + Txt(E, 'start_line') + ' ' + Txt(E, 'message');
    FRec.Add('marker is neither stale nor unused', Length(Mr) = 0, MrText);
    FRec.Add('positive control: without the marker the sink is found', Length(At) >= 1, '');
  finally
    MAll.Free;
    One.Free;
    All.Free;
    Fx.Free;
  end;
end;

procedure TDLT4as5V152TaintdedupTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V152TaintdedupTest.T5TaintdedupCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5TaintdedupCheck', ['exactly one taint-command-injection finding at uDedup.pas:27', 'exactly one taint-command-injection finding at uDedup.pas:35',
    'two taint findings in the fixture, one per sink', 'SpawnTwo: message summarises 1 source, 2 paths', 'SpawnTwo: --json paths keeps both paths (arg 0 and arg 1 via Wrap)',
    'SpawnTwo: one listed path crosses Wrap', 'message summarises 4 sources, 4 paths', 'message names the shortest path (source ParamStr, sink CreateProcess)',
    'message drops the old "+N more paths" tail', '--json paths keeps all 4 paths', 'every listed path runs source first, sink last', 'the paths name 4 distinct source sites',
    'path = paths[0], the shortest', 'lint <file> --db: one finding at :27 too', 'marker stamped on the sink line', 'markers suppress both merged findings',
    'marker is neither stale nor unused', 'positive control: without the marker the sink is found']);
  TDUnitX.RegisterTestFixture(TDLT4as5V152TaintdedupTest);

end.
