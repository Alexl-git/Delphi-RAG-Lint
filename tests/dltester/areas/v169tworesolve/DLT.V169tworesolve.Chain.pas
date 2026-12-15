unit DLT.V169tworesolve.Chain;

/// <summary>Lane EXT-TWORESOLVE (1.69, extraction): a chain holding several container Resolve&lt;I&gt; /
/// TryResolve&lt;I&gt; calls (`A.Resolve&lt;I&gt;.B.Resolve&lt;J&gt;`) gives one di-resolve ref PER call, whether the chain is a
/// statement, an assignment rhs or sits inside an expression. A Resolve nested in a call's argument is its own site.
/// A single Resolve still gives exactly one.</summary>
/// <remarks>Fixture fixtures\chain is copied to a scratch folder and indexed into a scratch DB. The tag at the end of a
/// fixture line names the interfaces (`RES`) its di-resolve refs must carry and the ones (`FIRE`)
/// di-resolve-unregistered must report there; each check compares the sorted list, so a duplicate or a wrong
/// interface fails as well as a missing row. The `single` lines are the negative control. Category
/// v169tworesolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Every Resolve of a multi-Resolve chain is recorded once and reaches di-resolve-unregistered.</summary>
  [TestFixture]
  [Category('v169tworesolve')]
  TDLTV169TworesolveChainTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V169TworesolveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  CUseUnit = 'TRUse.pas';
  CRuleRes = 'di-resolve-unregistered';
  CIndexed = 'fixture indexed';
  CNoOther = 'no di-resolve ref on an untagged line';
  CNoOtherFire = 'no di-resolve-unregistered finding on an untagged line';
  CFirePrefix = 'fires: ';
  CSql = 'SELECT r.start_line, r.name_text FROM refs r WHERE r.kind = ''di-resolve''';
  { The fixture's line labels; each is one check. }
  CSites: array [0 .. 17] of string = ('single assigned', 'single statement', 'single condition', 'single named',
    'two in a statement', 'two assigned', 'two in a condition', 'two in an argument', 'two named',
    'three in a statement', 'three in a condition', 'nested in the argument of a Resolve chain',
    'nested in a Resolve argument', 'mixed in a statement', 'mixed in a condition', 'unregistered statement',
    'unregistered condition', 'inner unregistered');
  CFires: array [0 .. 2] of string = ('unregistered statement', 'unregistered condition', 'inner unregistered');

{ The items sorted and joined: equal strings = equal multisets. }
function SortedText(const pItems: TArray<string>): string;
begin
  var Items: TArray<string>:= Copy(pItems);
  TArray.Sort<string>(Items);
  Result:= string.Join(' ', Items);
end;

{ The interface names following the word pTag on a fixture line. }
function Tagged(const pLine, pTag: string): TArray<string>;
begin
  Result:= nil;
  var M: TMatch:= TRegEx.Match(pLine, '// .*\b' + pTag + '((?: ITr\w)+)');
  if M.Success then Result:= M.Groups[1].Value.Trim.Split([' ']);
end;

{ The interfaces of the di-resolve rows on line pLine. }
function RowsAt(const pRows: TTwinRows; pLine: Integer): TArray<string>;
begin
  Result:= nil;
  for var Row in pRows.Rows do
    if Row[0] = IntToStr(pLine) then Result:= Result + [Row[1]];
end;

{ The interfaces di-resolve-unregistered names on line pLine (the `Resolve<I>` of the message). }
function FiresAt(const pFinds: TArray<TTwinFind>; pLine: Integer): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in TTwinKit.At(pFinds, CRuleRes, pLine) do
  begin
    var M: TMatch:= TRegEx.Match(F.Msg, '\bITr\w\b');
    Result:= Result + [if M.Success then M.Value else F.Msg];
  end;
end;

procedure TDLTV169TworesolveChainTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169tworesolve');
  try
    var Src: string:= Fx.P('chain');
    Fx.CopyFixture('tests\dltester\areas\v169tworesolve\fixtures\chain', 'chain');
    Fx.Put('cfg.json', '{}');
    var Db: string:= Fx.P('chain.sqlite');
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add(CIndexed, TFile.Exists(Db), '');
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, CSql);
    var Finds: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Fx.P('cfg.json'), '--rule', CRuleRes]);
    var Lines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, CUseUnit));
    var Stray: TArray<string>:= nil;
    var StrayFire: TArray<string>:= nil;
    for var i: Integer:= 0 to High(Lines) do
    begin
      var LineNo: Integer:= i + 1;
      var Want: TArray<string>:= Tagged(Lines[i], 'RES');
      var WantFire: TArray<string>:= Tagged(Lines[i], 'FIRE');
      var Got: string:= SortedText(RowsAt(Rows, LineNo));
      var GotFire: string:= SortedText(FiresAt(Finds, LineNo));
      if (Want = nil) and (Got <> '') then Stray:= Stray + [Format('%d:%s', [LineNo, Got])];
      if (WantFire = nil) and (GotFire <> '') then StrayFire:= StrayFire + [Format('%d:%s', [LineNo, GotFire])];
      if Want = nil then Continue;
      var M: TMatch:= TRegEx.Match(Lines[i], '// (.*?): RES');
      var Site: string:= M.Groups[1].Value;
      FRec.Add(Site, Got = SortedText(Want), Format('line %d got: %s; want: %s', [LineNo, Got, SortedText(Want)]));
      if WantFire <> nil then
        FRec.Add(CFirePrefix + Site, GotFire = SortedText(WantFire),
          Format('line %d got: %s; want: %s', [LineNo, GotFire, SortedText(WantFire)]));
    end;
    FRec.Add(CNoOther, Stray = nil, TTwinKit.Join(Stray));
    FRec.Add(CNoOtherFire, StrayFire = nil, TTwinKit.Join(StrayFire));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV169TworesolveChainTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV169TworesolveChainTest.V169TworesolveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

{ Every check id, in fixture order. }
function CheckIds: TArray<string>;
begin
  Result:= [CIndexed, CNoOther, CNoOtherFire];
  for var Site: string in CSites do
    Result:= Result + [Site];
  for var Fire: string in CFires do
    Result:= Result + [CFirePrefix + Fire];
end;

initialization
  TC4Registry.Add('V169TworesolveCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV169TworesolveChainTest);

end.
