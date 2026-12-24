unit DLT.V260effrule26.QueryMemo;

/// <summary>2.6 EFFRULE26-2: query-name-with-effect accepts the memo shapes side-effect-in-short-circuit accepts: a batch
/// fill of a second cache behind one probe, and cached routines that call each other. The same shapes beside a write of
/// a plain field are still reported.</summary>
/// <remarks>The cache class is in the fixture, so its members carry stored effects. Findings are looked up by the
/// line of the declaration, where the rule anchors.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The memo shapes of query-name-with-effect, with two controls that must fire.</summary>
  [TestFixture]
  [Category('v260effrule26')]
  TDLTV260QueryMemoTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, lints it once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260QueryMemoCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.TwinKit;

const
  CRule = 'query-name-with-effect';
  CIds: array[0..4] of string = (
    'index exit 0',
    'NEG: a batch fill of a second cache behind one probe',
    'NEG: cached routines that call each other',
    'PC: the batch fill beside a plain field write fires',
    'PC: the call cycle with a plain field write fires');

  CSrc = '''
    unit uAsk;
    interface
    type
      TKeyCache = class
      private
        FLast: Integer;
        FCount: Integer;
      public
        function ContainsKey(AKey: Integer): Boolean;
        function TryGetValue(AKey: Integer; out AValue: Boolean): Boolean;
        procedure Add(AKey: Integer; AValue: Boolean);
      end;
      TAsk = class
      private
        FSeen: TKeyCache;
        FTags: TKeyCache;
        FKinds: TKeyCache;
        FHits: Integer;
        function ScanIn(AKey, ADepth: Integer; out AFound: Boolean): Boolean;
        function ScanLogged(AKey, ADepth: Integer; out AFound: Boolean): Boolean;
      public
        function HasTag(AKey: Integer): Boolean;
        function HasTagCounted(AKey: Integer): Boolean;
        function IsKind(AKey, ADepth: Integer): Boolean;
        function IsKindLogged(AKey, ADepth: Integer): Boolean;
      end;
    implementation
    function TKeyCache.ContainsKey(AKey: Integer): Boolean;
    begin
      Result:= FLast = AKey;
    end;
    function TKeyCache.TryGetValue(AKey: Integer; out AValue: Boolean): Boolean;
    begin
      AValue:= FCount > 0;
      Result:= FLast = AKey;
    end;
    procedure TKeyCache.Add(AKey: Integer; AValue: Boolean);
    begin
      FLast:= AKey;
      FCount:= FCount + 1;
    end;
    function TAsk.HasTag(AKey: Integer): Boolean;
    begin
      if not FSeen.ContainsKey(AKey) then
      begin
        FSeen.Add(AKey, True);
        if AKey > 5 then FTags.Add(AKey, True);
      end;
      Result:= FTags.ContainsKey(AKey);
    end;
    function TAsk.HasTagCounted(AKey: Integer): Boolean;
    begin
      FHits:= AKey;
      if not FSeen.ContainsKey(AKey) then
      begin
        FSeen.Add(AKey, True);
        if AKey > 5 then FTags.Add(AKey, True);
      end;
      Result:= FTags.ContainsKey(AKey);
    end;
    function TAsk.ScanIn(AKey, ADepth: Integer; out AFound: Boolean): Boolean;
    begin
      AFound:= AKey > 0;
      Result:= (ADepth < 9) and IsKind(AKey - 1, ADepth + 1);
    end;
    function TAsk.IsKind(AKey, ADepth: Integer): Boolean;
    var
      Found: Boolean;
    begin
      if FKinds.TryGetValue(AKey, Result) then Exit;
      Result:= ScanIn(AKey, ADepth, Found);
      if not Found then Result:= False;
      FKinds.Add(AKey, Result);
    end;
    function TAsk.ScanLogged(AKey, ADepth: Integer; out AFound: Boolean): Boolean;
    begin
      AFound:= AKey > 0;
      FHits:= AKey;
      Result:= (ADepth < 9) and IsKindLogged(AKey - 1, ADepth + 1);
    end;
    function TAsk.IsKindLogged(AKey, ADepth: Integer): Boolean;
    var
      Found: Boolean;
    begin
      if FKinds.TryGetValue(AKey, Result) then Exit;
      Result:= ScanLogged(AKey, ADepth, Found);
      if not Found then Result:= False;
      FKinds.Add(AKey, Result);
    end;
    end.
    ''';

procedure TDLTV260QueryMemoTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260effrule262');
  try
    Fx.Put('src\uAsk.pas', CSrc);
    var Db: string:= Fx.P('ask.sqlite');
    FRec.Add(CIds[0], TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Db, '--deep']).ExitCode = 0, 'the index failed');
    var Text: string:= TTwinKit.Eng(Fx, ['lint-all', '--db', Db, '--library-db', 'none', '--rule', CRule]).StdOut;
    var Fires: TFunc<string, Boolean>:=
      function(pName: string): Boolean
      begin
        Result:= Text.Contains('uAsk.TAsk.' + pName + ' answers');
      end;
    FRec.Add(CIds[1], not Fires('HasTag'), Text);
    FRec.Add(CIds[2], not Fires('IsKind'), Text);
    FRec.Add(CIds[3], Fires('HasTagCounted'), Text);
    FRec.Add(CIds[4], Fires('IsKindLogged'), Text);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260QueryMemoTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260QueryMemoTest.V260QueryMemoCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260QueryMemoCheck', CIds);
  TDUnitX.RegisterTestFixture(TDLTV260QueryMemoTest);

end.
