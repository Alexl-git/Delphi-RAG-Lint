unit DLT.V260effrule26.CacheFill;

/// <summary>2.6 EFFRULE26: two rule-level false positives of side-effect-in-short-circuit.
/// (a) A Boolean routine whose only proven effect is the match state TRegEx.IsMatch keeps in the TRegEx it is given.
/// (b) A routine whose every own-field write fills a keyed cache, directly or through its callees: inline variables, an
/// exit guard with a statement before Exit, a mutually recursive pair with an out result, a once-per-key batch fill.
/// (c) 2.6 INTFP26: the exemption for a routine that only writes its parameters covers a fetched value (var / out), a
/// match state and a cache kept in an object parameter, never a value stored in an object the routine was given.
/// Each shape has positive controls that must stay reported.</summary>
/// <remarks>Spawned engine: a two-unit fixture library indexed --deep, a project resolved against it, then lint-all
/// --rule side-effect-in-short-circuit. A call site is found by its `// <id>` mark. Category v260effrule26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The regex match state and the cache-fill exemptions, with positive controls.</summary>
  [TestFixture]
  [Category('v260effrule26')]
  TDLTV260effrule26CacheFillTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixtures and runs the rule once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260effrule26Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs5.Common;

const
  SWITCH = 'DRAGLINT_LIBRARY_EFFECTS';
  RULE = 'side-effect-in-short-circuit';

  { call marks in FX_SRC: the first SILENT_COUNT must be silent, the rest must fire }
  SILENT_COUNT = 13;
  IDS: array[0..29] of string = ('rx_param', 'rx_field', 'inline_var', 'exit_block', 'recursive_out', 'batch_fill',
    'nested_probe', 'chain', 'else_fill', 'rx_const_param', 'obj_param_memo', 'obj_param_cache', 'rec_param_copy',
    'obj_param_write', 'obj_param_rx', 'obj_param_field', 'obj_param_collect',
    'rx_param_and_global', 'rx_param_assigned', 'fill_and_counter', 'first_time',
    'first_time_early', 'unprobed_fill', 'other_key', 'batch_unread', 'out_to_field', 'read_ahead', 'fill_and_clear',
    'config_refused', 'rx_param_other_lib');

  LIB_RX = '''
    unit System.RegularExpressions;
    interface
    type
      TEngine = class
        procedure Changed; virtual;
      end;
      TRegEx = record
      private
        FSubject: string;
        FEngine: TEngine;
      public
        function IsMatch(const Input: string): Boolean;
        procedure Reset(const Input: string);
      end;
    implementation
    procedure TEngine.Changed;
    begin
    end;
    function TRegEx.IsMatch(const Input: string): Boolean;
    begin
      FSubject := Input;
      FEngine.Changed;
      Result := FSubject <> '';
    end;
    procedure TRegEx.Reset(const Input: string);
    begin
      FSubject := Input;
      FEngine.Changed;
    end;
    end.
    ''';

  LIB_DICT = '''
    unit System.Generics.Collections;
    interface
    type
      TDictionary<K, V> = class
      private
        FCount: Integer;
      public
        procedure Add(const Key: K; const Value: V);
        procedure AddOrSetValue(const Key: K; const Value: V);
        procedure Clear;
        function ContainsKey(const Key: K): Boolean;
        function TryGetValue(const Key: K; out Value: V): Boolean;
      end;
    implementation
    procedure TDictionary<K, V>.Add(const Key: K; const Value: V);
    begin
      FCount := FCount + 1;
    end;
    procedure TDictionary<K, V>.AddOrSetValue(const Key: K; const Value: V);
    begin
      FCount := FCount + 1;
    end;
    procedure TDictionary<K, V>.Clear;
    begin
      FCount := 0;
    end;
    function TDictionary<K, V>.ContainsKey(const Key: K): Boolean;
    begin
      Result := FCount > 0;
    end;
    function TDictionary<K, V>.TryGetValue(const Key: K; out Value: V): Boolean;
    begin
      Value := Default(V);
      Result := FCount > 0;
    end;
    end.
    ''';

  FX_SRC = '''
    unit EffUse;
    interface
    uses
      System.RegularExpressions, System.Generics.Collections;
    type
      TBox = class
      private
        FRx: TRegEx;
        FVals: TDictionary<Integer, Integer>;
        FSeen: TDictionary<Integer, Boolean>;
        FTags: TDictionary<Integer, Boolean>;
        FHits: Integer;
        FLast: Integer;
        function Load(AKey: Integer; out AFound: Boolean): Integer;
        procedure Fetch(AKey: Integer; out AValue: Integer);
      public
        function RxField(const S: string): Boolean;
        function InlineVar(AKey: Integer): Integer;
        function ExitBlock(AKey: Integer): Integer;
        function Alias(AKey: Integer): Integer;
        function HasTag(AKey: Integer): Boolean;
        function NestedProbe(AKey: Integer): Integer;
        function Chain(AKey: Integer): Boolean;
        function ElseFill(AKey: Integer): Integer;
        function Counted(AKey: Integer): Integer;
        function FirstTime(AKey: Integer): Boolean;
        function FirstTimeEarly(AKey: Integer): Boolean;
        function Unprobed(AKey: Integer): Integer;
        function OtherKey(AKey: Integer): Integer;
        function BatchUnread(AKey: Integer): Integer;
        function OutToField(AKey: Integer): Integer;
        function ReadAhead: Boolean;
        function FillAndClear(AKey: Integer): Integer;
        procedure Run(Ok: Boolean; K: Integer; const S: string);
      end;
      TRec = record
        A: Integer;
        procedure Bump;
      end;
      TMemo = class
      private
        FKey: Integer;
      public
        procedure Add(AKey, AValue: Integer);
        function TryGetValue(AKey: Integer; out AValue: Integer): Boolean;
      end;
      TSink = class
      private
        FCount: Integer;
        FVals: TDictionary<Integer, Integer>;
      public
        procedure Note;
        function Cached(AKey: Integer): Integer;
      end;
    var
      GRx: TRegEx;
      GSink: TSink;
      GMemo: TMemo;
      GRec: TRec;
      GCount: Integer;
    function RxParam(var ARule: TRegEx; const S: string): Boolean;
    function RxParamGlobal(var ARule: TRegEx; const S: string): Boolean;
    function RxParamAssigned(var ARule: TRegEx; const S: string): Boolean;
    function RxParamReset(var ARule: TRegEx; const S: string): Boolean;
    function ConfigRefused(const S: string): Boolean;
    function RxConstParam(const ARule: TRegEx; const S: string): Boolean;
    function ObjParamMemo(const ASink: TSink; var ARule: TRegEx; const S: string): Boolean;
    function ObjParamWrite(const ASink: TSink; const S: string): Boolean;
    function ObjParamRx(const ASink: TSink; var ARule: TRegEx; const S: string): Boolean;
    function ObjParamField(const ASink: TSink; var ARule: TRegEx; const S: string): Boolean;
    function ObjParamCache(ACache: TMemo; AKey: Integer): Boolean;
    function ObjParamCollect(ASeen: TDictionary<Integer, Integer>; AKey: Integer): Boolean;
    function RecParamCopy(ARec: TRec; AKey: Integer): Boolean;
    implementation
    procedure TRec.Bump;
    begin
      A := A + 1;
    end;
    function RecParamCopy(ARec: TRec; AKey: Integer): Boolean;
    begin
      ARec.A := AKey;
      ARec.Bump;
      Result := ARec.A > 5;
    end;
    function ObjParamCache(ACache: TMemo; AKey: Integer): Boolean;
    var
      N: Integer;
    begin
      if not ACache.TryGetValue(AKey, N) then
      begin
        N := AKey * 2;
        ACache.Add(AKey, N);
      end;
      Result := N > 5;
    end;
    function ObjParamCollect(ASeen: TDictionary<Integer, Integer>; AKey: Integer): Boolean;
    begin
      ASeen.AddOrSetValue(AKey, 1);
      Result := AKey > 5;
    end;
    procedure TMemo.Add(AKey, AValue: Integer);
    begin
      FKey := AKey;
    end;
    function TMemo.TryGetValue(AKey: Integer; out AValue: Integer): Boolean;
    begin
      AValue := FKey;
      Result := AKey = FKey;
    end;
    procedure TSink.Note;
    begin
      FCount := FCount + 1;
    end;
    function TSink.Cached(AKey: Integer): Integer;
    begin
      if FVals.TryGetValue(AKey, Result) then Exit;
      Result := AKey * 2;
      FVals.Add(AKey, Result);
    end;
    function RxConstParam(const ARule: TRegEx; const S: string): Boolean;
    begin
      Result := ARule.IsMatch(S);
    end;
    function ObjParamMemo(const ASink: TSink; var ARule: TRegEx; const S: string): Boolean;
    begin
      Result := ARule.IsMatch(S) and (ASink.Cached(1) > 0);
    end;
    function ObjParamWrite(const ASink: TSink; const S: string): Boolean;
    begin
      ASink.Note;
      Result := S <> '';
    end;
    function ObjParamRx(const ASink: TSink; var ARule: TRegEx; const S: string): Boolean;
    begin
      ASink.Note;
      Result := ARule.IsMatch(S);
    end;
    function ObjParamField(const ASink: TSink; var ARule: TRegEx; const S: string): Boolean;
    begin
      ASink.FCount := 1;
      Result := ARule.IsMatch(S);
    end;
    function RxParam(var ARule: TRegEx; const S: string): Boolean;
    begin
      Result := ARule.IsMatch(S);
    end;
    function RxParamGlobal(var ARule: TRegEx; const S: string): Boolean;
    begin
      GCount := GCount + 1;
      Result := ARule.IsMatch(S);
    end;
    function RxParamAssigned(var ARule: TRegEx; const S: string): Boolean;
    begin
      GRx := ARule;
      Result := ARule.IsMatch(S);
    end;
    function RxParamReset(var ARule: TRegEx; const S: string): Boolean;
    begin
      ARule.Reset(S);
      Result := ARule.IsMatch(S);
    end;
    function ConfigRefused(const S: string): Boolean;
    begin
      Result := S <> '';
      if not Result then Exit;
      GCount := GCount + 1;
      Writeln(S);
    end;
    function TBox.RxField(const S: string): Boolean;
    begin
      Result := FRx.IsMatch(S);
    end;
    function TBox.InlineVar(AKey: Integer): Integer;
    begin
      if FVals.TryGetValue(AKey, Result) then Exit;
      var N: Integer := AKey;
      N := N * 2;
      Result := N;
      FVals.Add(AKey, Result);
    end;
    function TBox.ExitBlock(AKey: Integer): Integer;
    begin
      if FVals.TryGetValue(AKey, Result) then
      begin
        Result := Result + 1;
        Exit;
      end;
      Result := AKey;
      FVals.Add(AKey, Result);
    end;
    function TBox.Load(AKey: Integer; out AFound: Boolean): Integer;
    begin
      AFound := AKey > 0;
      Result := 0;
      if AFound then Result := Alias(AKey - 1);
    end;
    function TBox.Alias(AKey: Integer): Integer;
    var
      Found: Boolean;
    begin
      if FVals.TryGetValue(AKey, Result) then Exit;
      FVals.Add(AKey, 0);
      Result := Load(AKey, Found);
      if not Found then Result := 1;
      FVals.AddOrSetValue(AKey, Result);
    end;
    function TBox.HasTag(AKey: Integer): Boolean;
    begin
      if not FSeen.ContainsKey(AKey) then
      begin
        FSeen.Add(AKey, True);
        for var I: Integer := 0 to AKey do
          if I > 2 then FTags.AddOrSetValue(I, True);
      end;
      Result := FTags.ContainsKey(AKey);
    end;
    function TBox.NestedProbe(AKey: Integer): Integer;
    begin
      if not FSeen.ContainsKey(AKey) then
      begin
        FSeen.Add(AKey, True);
        for var I: Integer := 0 to AKey do
        begin
          var V: Integer;
          if not FVals.TryGetValue(I, V) then
          begin
            V := I;
            FVals.Add(I, V);
          end;
        end;
      end;
      if not FVals.TryGetValue(AKey, Result) then Result := 0;
    end;
    function TBox.Chain(AKey: Integer): Boolean;
    begin
      Result := HasTag(AKey);
      if Result then Exit;
      Result := NestedProbe(AKey) > 0;
    end;
    function TBox.ElseFill(AKey: Integer): Integer;
    begin
      if FVals.ContainsKey(AKey) then
        Result := 1
      else
      begin
        var N: Integer := AKey;
        N := N + 1;
        FVals.Add(AKey, N);
      end;
      FVals.TryGetValue(AKey, Result);
    end;
    function TBox.Counted(AKey: Integer): Integer;
    begin
      if FVals.TryGetValue(AKey, Result) then Exit;
      var N: Integer := AKey;
      FHits := FHits + 1;
      Result := N;
      FVals.Add(AKey, Result);
    end;
    function TBox.FirstTime(AKey: Integer): Boolean;
    begin
      if FSeen.ContainsKey(AKey) then Exit(False);
      var N: Integer := AKey;
      FSeen.Add(N, True);
      Result := True;
    end;
    function TBox.FirstTimeEarly(AKey: Integer): Boolean;
    begin
      var N: Integer := AKey;
      N := N + 1;
      Result := not FSeen.ContainsKey(N);
      if not FSeen.ContainsKey(N) then FSeen.Add(N, True);
    end;
    function TBox.Unprobed(AKey: Integer): Integer;
    begin
      var N: Integer := AKey;
      N := N + 1;
      FVals.AddOrSetValue(AKey, N);
      FVals.TryGetValue(AKey, Result);
    end;
    function TBox.OtherKey(AKey: Integer): Integer;
    begin
      if FVals.TryGetValue(AKey, Result) then Exit;
      var N: Integer := AKey;
      N := N + 1;
      Result := N;
      FVals.AddOrSetValue(N, Result);
    end;
    function TBox.BatchUnread(AKey: Integer): Integer;
    begin
      if not FSeen.ContainsKey(AKey) then
      begin
        FSeen.Add(AKey, True);
        for var I: Integer := 0 to AKey do
          FTags.AddOrSetValue(I, True);
      end;
      Result := AKey;
    end;
    procedure TBox.Fetch(AKey: Integer; out AValue: Integer);
    begin
      AValue := AKey;
    end;
    function TBox.OutToField(AKey: Integer): Integer;
    begin
      if FVals.TryGetValue(AKey, Result) then Exit;
      var N: Integer := AKey;
      Fetch(N, FLast);
      Result := N;
      FVals.Add(AKey, Result);
    end;
    function TBox.ReadAhead: Boolean;
    begin
      Result := FHits < 10;
      if Result then FHits := FHits + 1;
    end;
    function TBox.FillAndClear(AKey: Integer): Integer;
    begin
      if FVals.TryGetValue(AKey, Result) then Exit;
      var N: Integer := AKey;
      FSeen.Clear;
      Result := N;
      FVals.Add(AKey, Result);
    end;
    procedure TBox.Run(Ok: Boolean; K: Integer; const S: string);
    var
      X: Integer;
    begin
      X := 0;
      if Ok and RxParam(GRx, S) then X := 1; // rx_param;
      if Ok and RxField(S) then X := 1; // rx_field;
      if Ok and (InlineVar(K) > 0) then X := 1; // inline_var;
      if Ok and (ExitBlock(K) > 0) then X := 1; // exit_block;
      if Ok and (Alias(K) > 0) then X := 1; // recursive_out;
      if Ok and HasTag(K) then X := 1; // batch_fill;
      if Ok and (NestedProbe(K) > 0) then X := 1; // nested_probe;
      if Ok and Chain(K) then X := 1; // chain;
      if Ok and (ElseFill(K) > 0) then X := 1; // else_fill;
      if Ok and RxConstParam(GRx, S) then X := 1; // rx_const_param;
      if Ok and ObjParamMemo(GSink, GRx, S) then X := 1; // obj_param_memo;
      if Ok and ObjParamCache(GMemo, K) then X := 1; // obj_param_cache;
      if Ok and ObjParamCollect(GSink.FVals, K) then X := 1; // obj_param_collect;
      if Ok and RecParamCopy(GRec, K) then X := 1; // rec_param_copy;
      if Ok and ObjParamWrite(GSink, S) then X := 1; // obj_param_write;
      if Ok and ObjParamRx(GSink, GRx, S) then X := 1; // obj_param_rx;
      if Ok and ObjParamField(GSink, GRx, S) then X := 1; // obj_param_field;
      if Ok and RxParamGlobal(GRx, S) then X := 1; // rx_param_and_global;
      if Ok and RxParamAssigned(GRx, S) then X := 1; // rx_param_assigned;
      if Ok and RxParamReset(GRx, S) then X := 1; // rx_param_other_lib;
      if Ok and ConfigRefused(S) then X := 1; // config_refused;
      if Ok and (Counted(K) > 0) then X := 1; // fill_and_counter;
      if Ok and FirstTime(K) then X := 1; // first_time;
      if Ok and FirstTimeEarly(K) then X := 1; // first_time_early;
      if Ok and (Unprobed(K) > 0) then X := 1; // unprobed_fill;
      if Ok and (OtherKey(K) > 0) then X := 1; // other_key;
      if Ok and (BatchUnread(K) > 0) then X := 1; // batch_unread;
      if Ok and (OutToField(K) > 0) then X := 1; // out_to_field;
      if Ok and ReadAhead then X := 1; // read_ahead;
      if Ok and (FillAndClear(K) > 0) then X := 1; // fill_and_clear;
      FLast := X;
    end;
    end.
    ''';

/// <summary>1-based line of the fixture line that ends in the mark pId; 0 when none does.</summary>
function LineOf(const pLines: TArray<string>; const pId: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].TrimRight.EndsWith('// ' + pId + ';') then
      Exit(I + 1);
end;

procedure TDLTV260effrule26CacheFillTest.SetupFixture;

  procedure AddCheck(const pLines: TArray<string>; const pId, pHits: string; pWanted: Boolean);
  begin
    var Ln: Integer:= LineOf(pLines, pId);
    var Hit: Boolean:= pHits.Contains(',' + IntToStr(Ln) + ',');
    FRec.Add(pId, (Ln > 0) and (Hit xor not pWanted), 'line ' + IntToStr(Ln) + ' hits ' + pHits);
  end;

begin
  FRec:= TC4Rec.Create;
  var Saved: string:= GetEnvironmentVariable(SWITCH);
  var Fx: TC4Fx:= TC4Fx.Create('v260effrule26');
  try
    Fx.Put('lib\System.RegularExpressions.pas', LIB_RX);
    Fx.Put('lib\System.Generics.Collections.pas', LIB_DICT);
    Fx.Put('proj\EffUse.pas', FX_SRC);
    var Lib: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('proj.sqlite');
    S5SetEnv(SWITCH, '');
    S5Go(Fx, Fx.Work, ['index', Fx.P('lib'), '--deep', '--db', Lib]);
    S5Go(Fx, Fx.Work, ['index', Fx.P('proj'), '--db', Db, '--library-db', Lib]);
    var Hits: string:= ',';
    for var F: TTwinFind in TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', Lib, '--rule', RULE]) do
      if SameText(F.Rule, RULE) then
        Hits:= Hits + IntToStr(F.Line) + ',';  // dl:ok concat-in-loop@bb16 -- REVIEWED 2026-12-23 EFFRULE26: a dozen findings in a test
    var Lines: TArray<string>:= Fx.Text('proj\EffUse.pas').Replace(#13, '').Split([#10]);
    for var I: Integer:= 0 to High(IDS) do
      AddCheck(Lines, IDS[I], Hits, I >= SILENT_COUNT);
  finally
    Fx.Free;
    S5RestoreEnv(SWITCH, Saved);
  end;
end;

procedure TDLTV260effrule26CacheFillTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260effrule26CacheFillTest.V260effrule26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260effrule26Check', IDS);
  TDUnitX.RegisterTestFixture(TDLTV260effrule26CacheFillTest);

end.
