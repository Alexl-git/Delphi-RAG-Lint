unit DLT.T4cs5.ResolutionKind;

/// <summary>Twin of run_resolution_kind.ps1 (XERJ item 3): every caller / callee row of the --json answers carries a `resolution` key, LAST, derived from columns the index already has: exact (certain edge), ambiguous, external (the callee lives in a scratch library DB) or name-only (matched by name alone). Surfaces: find-callers --resolved, find-callers by name, find-callees, usages, context json and markdown. Positive controls: one answer holds an exact AND a name-only row, each of the four kinds is seen, and the same site without a library DB is name-only.</summary>
/// <remarks>16 runner checks -> 16 tests, 1:1. Spawned engine; stdout only is parsed from the first `[` or `{` (the runner's JsonOf, stderr discarded); the library arm indexes a scratch library DB made from the committed xtyped fixture, never a real one. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolution_kind.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5ResolutionKindTest = class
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
    procedure T1ResolutionKindCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Process,
  DLT.T4cs5.Common;

const
  IDS: array[0..15] of string = ('resolved Solo: one row, resolution=exact', 'resolved Solo: resolution is the LAST key of the row',
    'resolved Pick: literal-argument overload calls are exact, an unreadable-shape call stays ambiguous',
    'resolved A_Predicate: a callback reach is name-only', 'resolved text: totals line names the kinds',
    'name path Solo: json rows carry resolution', 'CONTROL name path Solo: an exact row AND a name-only row in one answer',
    'name path Missing: an undeclared callee is name-only', 'name path text: totals line names the kinds',
    'find-callees: resolved edges carry exact and ambiguous', 'usages: calls rows carry exact and name-only',
    'context json: caller_resolution counts exact >= 1 and name-only >= 1', 'context markdown: a name-only caller is suffixed [name-only]',
    'external: a library-bound call is resolution=external', 'CONTROL external: same site without a library DB is name-only',
    'find-callees external rows are resolution=external');
  SRC = '''
    unit uResKind;

    interface

    type
      TPickPred = function(const AItem: string): Boolean;

      TWorker = class
      public
        function Solo: Integer;
        function Pick(const AName: string): Integer; overload;
        function Pick(AIndex: Integer): Integer; overload;
      end;

    function A_Predicate(const AItem: string): Boolean;
    procedure Driver;
    procedure Stray;

    implementation

    function TWorker.Solo: Integer;
    begin
      Result := 1;
    end;

    function TWorker.Pick(const AName: string): Integer;
    begin
      Result := Length(AName);
    end;

    function TWorker.Pick(AIndex: Integer): Integer;
    begin
      Result := AIndex;
    end;

    function A_Predicate(const AItem: string): Boolean;
    begin
      Result := AItem <> '';
    end;

    procedure Choose(P: TPickPred);
    begin
      if Assigned(P) then Writeln('chosen');
    end;

    procedure Driver;
    var
      W: TWorker;
    begin
      Choose(A_Predicate);
      W := TWorker.Create;
      try
        W.Solo;
        W.Pick('a');
        W.Pick(1);
        W.Pick(Trim('a'));
        Missing(3);
      finally
        W.Free;
      end;
    end;

    procedure Stray;
    var
      V: TNotDeclaredAnywhere;
    begin
      V.Solo;
    end;

    end.
    ''';

/// <summary>The runner's JsonOf: stdout from the first [ or { onward.</summary>
function JsonText(const pStdOut: string): string;
begin
  var B1: Integer:= pStdOut.IndexOf('[');
  var B2: Integer:= pStdOut.IndexOf('{');
  var B: Integer:= (if B1 < 0 then B2 else if B2 < 0 then B1 else Min(B1, B2));
  Result:= (if B < 0 then '' else pStdOut.Substring(B));
end;

/// <summary>The `resolution` of each row of a JSON array, sorted; rows without the key give an empty entry.</summary>
function Kinds(pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  if pJ is TJSONArray then
    for var E: TJSONValue in TJSONArray(pJ) do
      Result:= Result + [C4Str(E, 'resolution')];
end;

function KindList(pJ: TJSONValue): string;
begin
  Result:= string.Join(',', Kinds(pJ));
end;

function HasKind(pJ: TJSONValue; const pKind: string): Boolean;
begin
  Result:= False;
  for var K: string in Kinds(pJ) do
    if K = pKind then
      Exit(True);
end;

function NoneMissing(pJ: TJSONValue): Boolean;
begin
  Result:= True;
  for var K: string in Kinds(pJ) do
    if K = '' then
      Result:= False;
end;

function SortedKinds(pJ: TJSONValue): string;
begin
  var L: TArray<string>:= Kinds(pJ);
  TArray.Sort<string>(L, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
  Result:= string.Join(',', L);
end;

procedure TDLT4cs5ResolutionKindTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5reskind');
  try
    Fx.Put('src\uResKind.pas', SRC);
    var Db: string:= Fx.P('fix.sqlite');
    var Out_: TFunc<TArray<string>, string>:= function(pArgs: TArray<string>): string
      begin
        Result:= S5Go(Fx, Fx.Work, pArgs).StdOut;
      end;
    var JsonOf: TFunc<TArray<string>, TJSONValue>:= function(pArgs: TArray<string>): TJSONValue
      begin
        Result:= TJSONObject.ParseJSONValue(JsonText(Out_(pArgs)));
      end;
    S5Go(Fx, Fx.Work, ['index', Fx.P('src'), '--db', Db]);
    // find-callers --resolved
    var Raw: string:= JsonText(Out_(['query', 'find-callers', '--name', 'Solo', '--resolved', '--json', '--db', Db]));
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Raw);
    try
      FRec.Add(IDS[0], (J is TJSONArray) and (TJSONArray(J).Count = 1) and (Kinds(J)[0] = 'exact'), 'got=' + KindList(J));
      FRec.Add(IDS[1], S5Cx(Raw, '"resolution":\s*"exact"\s*\}'), 'key order');
    finally
      J.Free;
    end;
    J:= JsonOf(['query', 'find-callers', '--name', 'Pick', '--resolved', '--json', '--db', Db]);
    try
      FRec.Add(IDS[2], SortedKinds(J) = 'ambiguous,exact,exact', 'got=' + SortedKinds(J));
    finally
      J.Free;
    end;
    J:= JsonOf(['query', 'find-callers', '--name', 'A_Predicate', '--resolved', '--json', '--db', Db]);
    try
      var Hit: Boolean:= False;
      if J is TJSONArray then
        for var E: TJSONValue in TJSONArray(J) do
          if (C4Str(E, 'confidence') = 'callback') and (C4Str(E, 'resolution') = 'name-only') then
            Hit:= True;
      FRec.Add(IDS[3], Hit, 'got=' + KindList(J));
    finally
      J.Free;
    end;
    var Tx: string:= Out_(['query', 'find-callers', '--name', 'Pick', '--resolved', '--db', Db]);
    FRec.Add(IDS[4], C4Rx(Tx, '\d+ callers? \(.*\d+ ambiguous'), Tx.Trim);
    // find-callers (name path): POSITIVE CONTROL exact + name-only in ONE answer
    J:= JsonOf(['query', 'find-callers', '--name', 'Solo', '--json', '--db', Db]);
    try
      FRec.Add(IDS[5], NoneMissing(J) and (Length(Kinds(J)) >= 2), 'got=' + KindList(J));  // dl:ok magic-literal@bba0 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      FRec.Add(IDS[6], HasKind(J, 'exact') and HasKind(J, 'name-only'), 'got=' + KindList(J));
    finally
      J.Free;
    end;
    J:= JsonOf(['query', 'find-callers', '--name', 'Missing', '--json', '--db', Db]);
    try
      var AllNameOnly: Boolean:= True;
      for var K: string in Kinds(J) do
        if K <> 'name-only' then
          AllNameOnly:= False;
      FRec.Add(IDS[7], (Length(Kinds(J)) >= 1) and AllNameOnly, 'got=' + KindList(J));
    finally
      J.Free;
    end;
    var Nt: string:= Out_(['query', 'find-callers', '--name', 'Solo', '--db', Db]);
    FRec.Add(IDS[8], C4Rx(Nt, '\d+ caller\(s\) \(') and C4Rx(Nt, 'exact') and C4Rx(Nt, 'name-only'), Nt.Trim);
    // find-callees
    J:= JsonOf(['find-callees', '--qname', 'uResKind.Driver', '--json', '--db', Db]);
    try
      FRec.Add(IDS[9], HasKind(J, 'exact') and HasKind(J, 'ambiguous') and NoneMissing(J), 'got=' + KindList(J));
    finally
      J.Free;
    end;
    // usages
    J:= JsonOf(['usages', '--name', 'Solo', '--json', '--db', Db]);
    try
      var Uk: TArray<string>:= nil;
      if J is TJSONObject then
        for var E: TJSONObject in C4Objs(J, 'calls') do
          Uk:= Uk + [C4Str(E, 'resolution')];
      var Ue: Boolean:= False;
      var Un: Boolean:= False;
      for var K: string in Uk do
      begin
        Ue:= Ue or (K = 'exact');
        Un:= Un or (K = 'name-only');
      end;
      FRec.Add(IDS[10], Ue and Un, 'got=' + string.Join(',', Uk));
    finally
      J.Free;
    end;
    // context
    J:= JsonOf(['context', '--task', 'modify uResKind.TWorker.Solo', '--format', 'json', '--db', Db]);
    try
      var Cr: TJSONValue:= (if J is TJSONObject then TJSONObject(J).GetValue('caller_resolution') else nil);
      FRec.Add(IDS[11], (Cr <> nil) and (C4Int(Cr, 'exact') >= 1) and (C4Int(Cr, 'name-only') >= 1), 'got=' + (if Cr = nil then '' else Cr.ToJSON));
    finally
      J.Free;
    end;
    var Cm: string:= Out_(['context', '--task', 'modify uResKind.TWorker.Solo', '--db', Db, '--format', 'markdown']);
    FRec.Add(IDS[12], C4Rx(Cm, '\[name-only\]'), '');
    // external (a scratch library DB)
    Fx.CopyFixture('tests\callresolve\fixtures\xtyped', 'xt');
    TDirectory.CreateDirectory(Fx.P('lib'));
    TDirectory.CreateDirectory(Fx.P('app'));
    TFile.Copy(Fx.P('xt\xt_lib.pas'), Fx.P('lib\xt_lib.pas'));
    TFile.Copy(Fx.P('xt\xt_app.pas'), Fx.P('app\xt_app.pas'));
    TFile.Copy(Fx.P('xt\xt_app2.pas'), Fx.P('app\xt_app2.pas'));
    var LibDb: string:= Fx.P('lib.sqlite');
    var AppxDb: string:= Fx.P('appx.sqlite');
    var AppDb: string:= Fx.P('app.sqlite');
    S5Go(Fx, Fx.Work, ['index', Fx.P('lib'), '--db', LibDb]);
    S5Go(Fx, Fx.Work, ['index', Fx.P('app'), '--db', AppxDb, '--library-db', LibDb]);
    S5Go(Fx, Fx.Work, ['index', Fx.P('app'), '--db', AppDb]);
    J:= JsonOf(['query', 'find-callers', '--name', 'Read', '--json', '--db', AppxDb]);
    try
      FRec.Add(IDS[13], HasKind(J, 'external'), 'got=' + KindList(J));
    finally
      J.Free;
    end;
    J:= JsonOf(['query', 'find-callers', '--name', 'Read', '--json', '--db', AppDb]);
    try
      FRec.Add(IDS[14], (Length(Kinds(J)) >= 1) and not HasKind(J, 'external') and HasKind(J, 'name-only'), 'got=' + KindList(J));
    finally
      J.Free;
    end;
    J:= JsonOf(['find-callees', '--qname', 'xt_app.Go', '--json', '--db', AppxDb]);
    try
      var Ext: Boolean:= False;
      if J is TJSONArray then
        for var E: TJSONValue in TJSONArray(J) do
          if C4IsTrue(E, 'external') and (C4Str(E, 'resolution') = 'external') then
            Ext:= True;
      FRec.Add(IDS[15], Ext, 'got=' + KindList(J));
    finally
      J.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs5ResolutionKindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5ResolutionKindTest.T1ResolutionKindCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ResolutionKindCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4cs5ResolutionKindTest);

end.
