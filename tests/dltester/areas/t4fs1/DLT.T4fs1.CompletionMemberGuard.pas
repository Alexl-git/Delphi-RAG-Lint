unit DLT.T4fs1.CompletionMemberGuard;

/// <summary>Twin of run_completion_member_guard.ps1: member completion after `Local.` follows the TYPE of the local. Case 1 type + usage in ONE index, case 2 type in a SEPARATE library-Win64.sqlite-named scratch index (project DB first), case 3 visibility (private hidden from other units, protected only in descendants, own privates inside the declaring unit), case 4 a typed prefix after the dot stays member completion (no global-prefix leak), case 6 caret mid-line with text to its right, case 5 detail qualifiers ([private] / [protected] / read-only / write-only / none), negative control.</summary>
/// <remarks>Same 43 checks as the runner (1:1). The runner was listed as library-db-blocked by a keyword match: its "library" index is a scratch copy of its own fixture, named library-Win64.sqlite so the LSP treats it as the platform library (DRAGLINT_CONTEXT_DEFAULTS pointed at a missing file, as the runner). Three scripted LSP sessions (TT4fRpc.LspSession, stdin from a file, spawned engine): one on the combined index (4 completions), the cross-store one (--db usage --db types), one on the types index (the detail map and the labels come from the SAME response, the runner ran it twice). Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_completion_member_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1CompletionMemberGuardTest = class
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
    procedure T1MemberCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.StrUtils,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  TypesSrc =
    'unit FixtureTypes;'#10#10'interface'#10#10'type'#10'  TFixtureBase = class'#10'  public'#10'    procedure BaseOnlyMethod;'#10'  end;'#10#10 +
    '  TFixtureThing = class(TFixtureBase)'#10'  private'#10'    FHiddenField: Integer;'#10'  protected'#10'    ProtField: Integer;'#10'  public'#10 +
    '    ThingField: Integer;'#10'    procedure ThingMethod;'#10'    function ThingFunc: Integer;'#10'    procedure SetOnly(AValue: Integer);'#10 +
    '    { All four accessor shapes, so the SILENCE on read/write is asserted as'#10'      deliberately as the markers on read-only and write-only. }'#10 +
    '    property PropRead: Integer read FHiddenField;'#10'    property PropWrite: Integer write SetOnly;'#10 +
    '    property PropBoth: Integer read FHiddenField write FHiddenField;'#10'  end;'#10#10 +
    '  { Bait for case 4. PUBLIC, matches the ''Th'' prefix, and belongs to a class'#10'    nothing else references -- so it is reachable ONLY by an unscoped global'#10 +
    '    prefix search. If it ever shows up in a `Local.Th` list, member completion'#10'    has silently degraded into that search again. }'#10 +
    '  TUnrelatedDecoy = class'#10'  public'#10'    ThievingDecoy: Integer;'#10'  end;'#10#10'implementation'#10#10'procedure TFixtureBase.BaseOnlyMethod;'#10'begin'#10'end;'#10#10 +
    'procedure TFixtureThing.ThingMethod;'#10'begin'#10'end;'#10#10'procedure TFixtureThing.SetOnly(AValue: Integer);'#10'begin'#10'  FHiddenField := AValue;'#10'end;'#10#10 +
    'function TFixtureThing.ThingFunc: Integer;'#10'var'#10'  Mine: TFixtureThing;'#10'begin'#10'  Mine.'#10'    ThingMethod;'#10'  Result := 0;'#10'end;'#10#10'end.'#10;
  UsageSrc =
    'unit FixtureUsage;'#10#10'interface'#10#10'procedure UseTheThing;'#10#10'implementation'#10#10'uses'#10'  FixtureTypes;'#10#10'type'#10'  TOutsiderDescendant = class(TFixtureThing)'#10 +
    '  public'#10'    procedure Poke;'#10'  end;'#10#10'procedure UseTheThing;'#10'var'#10'  Local: TFixtureThing;'#10'begin'#10'  Local.'#10'    ThingMethod;'#10'end;'#10#10 +
    'procedure TypeAfterDot;'#10'var'#10'  Local: TFixtureThing;'#10'begin'#10'  Local.Th'#10'end;'#10#10'procedure TrailingTextAfterCaret;'#10'var'#10'  Local: TFixtureThing;'#10 +
    '  S: Integer;'#10'begin'#10'  S := Local.;'#10'end;'#10#10'procedure TOutsiderDescendant.Poke;'#10'var'#10'  Kin: TFixtureThing;'#10'begin'#10'  Kin.'#10'    ThingMethod;'#10'end;'#10#10'end.'#10;
  Expected: array[0..3] of string = ('ThingMethod', 'ThingFunc', 'ThingField', 'BaseOnlyMethod');
  IdFirst = 11;

type
  /// <summary>The labels of one completion response and the detail per label (last wins, as the runner's map).</summary>
  TLabels = record
    /// <summary>The labels in order.</summary>
    Names: TArray<string>;
    /// <summary>The details by label.</summary>
    Details: TArray<TArray<string>>;
  end;

/// <summary>Collects labels and details of request pId.</summary>
function Collect(pR: TT4fRpcResult; pId: Integer): TLabels;
begin
  Result.Names:= nil;
  Result.Details:= nil;
  var Items: TJSONArray:= TT4s1.ItemsOf(pR, pId);
  if Items <> nil then
    for var V: TJSONValue in Items do
    begin
      Result.Names:= Result.Names + [TT4s1.Str(V, 'label')];
      var Pair: TArray<string>:= [TT4s1.Str(V, 'label'), TT4s1.Str(V, 'detail')];
      Result.Details:= Result.Details + [Pair];
    end;
end;

/// <summary>PowerShell -contains (case-insensitive).</summary>
function Has(const pL: TLabels; const pName: string): Boolean;
begin
  Result:= False;
  for var N: string in pL.Names do
    if SameText(N, pName) then
      Exit(True);
end;

/// <summary>The detail of a label ('' when none; last wins).</summary>
function Det(const pL: TLabels; const pName: string): string;
begin
  Result:= '';
  for var D: TArray<string> in pL.Details do
    if SameText(D[0], pName) then
      Result:= D[1];
end;

/// <summary>Names not matching the Th* prefix.</summary>
function OffPrefix(const pL: TLabels): string;
begin
  Result:= '';
  for var N: string in pL.Names do
    if not N.StartsWith('Th', True) then
      Result:= Result + (if Result = '' then '' else ',') + N;
end;

/// <summary>Joined names for failure detail.</summary>
function Got(const pL: TLabels): string;
begin
  Result:= 'got: ' + string.Join(',', pL.Names);
end;

/// <summary>0-based index of the first line whose TrimRight equals pWanted; -1 when none.</summary>
function LineEq(const pText, pWanted: string): Integer;
begin
  Result:= -1;
  var L: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(L) do
    if TrimRight(L[I]) = pWanted then
      Exit(I);
end;

/// <summary>One completion request at the end of line pLn (0-based) of pText, caret at pCol (-1 = end of the trimmed line).</summary>
function Probe(const pUri, pText: string; pLn, pCol: Integer): TT4fLspReq;
begin
  var Ln: Integer:= Max(pLn, 0);
  Result:= TT4fLspReq.Req('textDocument/completion', TT4fRpc.PosParams(pUri, Ln, (if pCol >= 0 then pCol else Length(TrimRight(TT4s1.LineAt(pText, Ln))))));
end;

procedure TDLT4fs1CompletionMemberGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs1-cmg');
  var Env: string:= Fx.P('no-defaults.json');
  SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(Env));
  try
    Fx.Put('types\FixtureTypes.pas', TypesSrc);
    Fx.Put('usage\FixtureUsage.pas', UsageSrc);
    var UsageFile: string:= Fx.P('usage\FixtureUsage.pas');
    var TypesFile: string:= Fx.P('types\FixtureTypes.pas');
    var UsageUri: string:= 'file:///' + UsageFile.Replace('\', '/');
    var TypesUri: string:= 'file:///' + TypesFile.Replace('\', '/');
    var DotLine: Integer:= LineEq(UsageSrc, '  Local.');
    FRec.Add('located the "Local." line in the fixture', DotLine >= 0, 'line0=' + IntToStr(DotLine));
    var KinLine: Integer:= LineEq(UsageSrc, '  Kin.');
    var ThLine: Integer:= LineEq(UsageSrc, '  Local.Th');
    var MidLine: Integer:= LineEq(UsageSrc, '  S := Local.;');
    var SelfLine: Integer:= LineEq(TypesSrc, '  Mine.');
    // case 1 + 3 + 4 + 6: one session on the combined index
    var Db1: string:= Fx.P('both.sqlite');
    FRec.Add('built the combined index', (TT4s1.Idx(Fx, Fx.Work, Db1) = 0) and TFile.Exists(Db1));
    var Mid0: Integer:= (if MidLine >= 0 then TT4s1.LineAt(UsageSrc, MidLine).IndexOf('.') + 1 else 0);
    var Fx1: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, Fx.Work, TT4fDb.Guard(Db1), [Probe(UsageUri, UsageSrc, DotLine, -1),
      Probe(UsageUri, UsageSrc, KinLine, -1), Probe(UsageUri, UsageSrc, ThLine, -1), Probe(UsageUri, UsageSrc, MidLine, Mid0)], []);
    // case 2: the cross-store session (project DB first, then the platform-library-named scratch index)
    var DbT: string:= Fx.P('library-Win64.sqlite');
    var DbU: string:= Fx.P('usage.sqlite');
    TT4s1.Idx(Fx, Fx.P('types'), DbT);
    TT4s1.Idx(Fx, Fx.P('usage'), DbU);
    var Fx2: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, Fx.Work, TT4fDb.Guard(DbU), [Probe(UsageUri, UsageSrc, DotLine, -1)], ['--db', TT4fDb.Guard(DbT)]);
    // case 3 own-unit + case 5: the types index, probed inside the declaring unit
    var Fx3: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, Fx.Work, TT4fDb.Guard(DbT), [Probe(TypesUri, TypesSrc, SelfLine, -1)], []);
    try
      var G1: TLabels:= Collect(Fx1, IdFirst);
      FRec.Add('completion returned items at all', Length(G1.Names) > 0, 'count=' + IntToStr(Length(G1.Names)));
      for var E: string in Expected do
        FRec.Add('offers ' + E, Has(G1, E), Got(G1));
      FRec.Add('built both split indexes', TFile.Exists(DbT) and TFile.Exists(DbU));
      var G2: TLabels:= Collect(Fx2, IdFirst);
      FRec.Add('cross-store completion returned items', Length(G2.Names) > 0, 'count=' + IntToStr(Length(G2.Names)));
      for var E: string in Expected do
        FRec.Add('offers ' + E + ' across stores', Has(G2, E), Got(G2));
      FRec.Add('private field not offered from another unit', not Has(G1, 'FHiddenField'), 'FHiddenField leaked across units');
      FRec.Add('public members still offered (filter is not swallowing everything)', Has(G1, 'ThingField') and Has(G1, 'ThingMethod'));
      FRec.Add('protected NOT offered in a non-descendant context', not Has(G1, 'ProtField'), 'ProtField leaked into a standalone procedure');
      FRec.Add('located the descendant "Kin." probe', KinLine >= 0, 'line0=' + IntToStr(KinLine));
      var GD: TLabels:= Collect(Fx1, IdFirst + 1);
      FRec.Add('protected IS offered inside a descendant', Has(GD, 'ProtField'), Got(GD));
      FRec.Add('private still hidden even in a descendant', not Has(GD, 'FHiddenField'));
      FRec.Add('located the same-unit "Mine." probe', SelfLine >= 0, 'line0=' + IntToStr(SelfLine));
      var G3: TLabels:= Collect(Fx3, IdFirst);
      FRec.Add('own privates ARE offered inside the declaring unit', Has(G3, 'FHiddenField'), 'count=' + IntToStr(Length(G3.Names)) + ' ' + Got(G3));
      FRec.Add('located the "Local.Th" probe', ThLine >= 0, 'line0=' + IntToStr(ThLine));
      var G4: TLabels:= Collect(Fx1, IdFirst + 2);
      FRec.Add('still returns members', Length(G4.Names) > 0, 'count=' + IntToStr(Length(G4.Names)));
      FRec.Add('narrowed to the typed prefix', OffPrefix(G4) = '', 'off-prefix: ' + OffPrefix(G4));
      FRec.Add('offers ThingMethod / ThingFunc / ThingField', Has(G4, 'ThingMethod') and Has(G4, 'ThingFunc') and Has(G4, 'ThingField'));
      FRec.Add('does NOT leak the unrelated ThievingDecoy', not Has(G4, 'ThievingDecoy'), 'global prefix search is still in play');
      FRec.Add('does NOT leak protected/private on a prefix match', not Has(G4, 'FHiddenField') and not Has(G4, 'ProtField'));
      FRec.Add('located the "S := Local.;" probe', MidLine >= 0, 'line0=' + IntToStr(MidLine));
      var G6: TLabels:= Collect(Fx1, IdFirst + 3);  // dl:ok magic-literal@0e9e -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
      FRec.Add('returns members despite the trailing semicolon', Length(G6.Names) > 0, 'count=' + IntToStr(Length(G6.Names)));
      FRec.Add('offers ThingMethod mid-line', Has(G6, 'ThingMethod'), Got(G6));
      FRec.Add('still visibility-filtered mid-line', not Has(G6, 'FHiddenField') and not Has(G6, 'ProtField'));
      FRec.Add('private field marked [private]', Det(G3, 'FHiddenField').StartsWith('[private]', True), 'got: ' + Det(G3, 'FHiddenField'));
      FRec.Add('protected field marked [protected]', Det(G3, 'ProtField').StartsWith('[protected]', True), 'got: ' + Det(G3, 'ProtField'));
      FRec.Add('read-only property marked', ContainsText(Det(G3, 'PropRead'), 'read-only'), 'got: ' + Det(G3, 'PropRead'));
      FRec.Add('write-only property marked', ContainsText(Det(G3, 'PropWrite'), 'write-only'), 'got: ' + Det(G3, 'PropWrite'));
      FRec.Add('read/write property carries NO accessor marker', not ContainsText(Det(G3, 'PropBoth'), 'read-only') and not ContainsText(Det(G3, 'PropBoth'), 'write-only'),
        'got: ' + Det(G3, 'PropBoth'));
      FRec.Add('public field carries no qualifier at all', not Det(G3, 'ThingField').StartsWith('['), 'got: ' + Det(G3, 'ThingField'));
      FRec.Add('does not offer a member that exists nowhere', not Has(G1, 'NoSuchMemberZZ'));
    finally
      Fx3.Free;
      Fx2.Free;
      Fx1.Free;
    end;
  finally
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', nil);
    Fx.Free;
  end;
end;

procedure TDLT4fs1CompletionMemberGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1CompletionMemberGuardTest.T1MemberCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MemberCheck', ['located the "Local." line in the fixture', 'built the combined index', 'completion returned items at all',
    'offers ThingMethod', 'offers ThingFunc', 'offers ThingField', 'offers BaseOnlyMethod', 'built both split indexes',
    'cross-store completion returned items', 'offers ThingMethod across stores', 'offers ThingFunc across stores', 'offers ThingField across stores',
    'offers BaseOnlyMethod across stores', 'private field not offered from another unit',
    'public members still offered (filter is not swallowing everything)', 'protected NOT offered in a non-descendant context',
    'located the descendant "Kin." probe', 'protected IS offered inside a descendant', 'private still hidden even in a descendant',
    'located the same-unit "Mine." probe', 'own privates ARE offered inside the declaring unit', 'located the "Local.Th" probe',
    'still returns members', 'narrowed to the typed prefix', 'offers ThingMethod / ThingFunc / ThingField', 'does NOT leak the unrelated ThievingDecoy',
    'does NOT leak protected/private on a prefix match', 'located the "S := Local.;" probe', 'returns members despite the trailing semicolon',
    'offers ThingMethod mid-line', 'still visibility-filtered mid-line', 'private field marked [private]', 'protected field marked [protected]',
    'read-only property marked', 'write-only property marked', 'read/write property carries NO accessor marker', 'public field carries no qualifier at all',
    'does not offer a member that exists nowhere']);
  TDUnitX.RegisterTestFixture(TDLT4fs1CompletionMemberGuardTest);

end.
