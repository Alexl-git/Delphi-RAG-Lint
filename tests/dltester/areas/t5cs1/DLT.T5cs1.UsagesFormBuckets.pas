unit DLT.T5cs1.UsagesFormBuckets;

/// <summary>Twin of run_usages_form_buckets.ps1: the IDE Find Usages tree renders EVERY bucket `usages --json` returns: a one-unit fixture raising and handling EFix is indexed, the array-valued top-level keys of `usages --name EFix --json` are the buckets, and each must be rendered by an AddRefGroup / TryGetValue&lt;TJSONArray&gt; call in UsagesForm.ParseUsagesGrouped; a bucket the form does not render is reported missing (positive control).</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1. Spawned engine (index + usages --json); the form source is read from the worktree. The runner's -IndexDb / -Name switches are not twinned (the battery default arm, the fixture index, is). Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_usages_form_buckets.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1UsagesFormBucketsTest = class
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
    procedure T1UsagesFormBucketsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T5cs1.Common;

const
  ID_01 = 'the engine answered with array buckets';
  ID_02 = 'ParseUsagesGrouped found';
  ID_03 = 'every bucket the engine returns is rendered';
  ID_04 = 'positive control: an unrendered bucket is reported';

  MIN_BUCKETS = 5;

/// <summary>The runner's Get-Missing: the bucket names the form body does not render.</summary>
function MissingOf(const pNames: TArray<string>; const pBody: string): TArray<string>;
begin
  Result:= nil;
  for var N: string in pNames do
  begin
    var K: string:= TRegEx.Escape(N);
    if not (C4Rx(pBody, 'AddRefGroup\(''' + K + '''') or C4Rx(pBody, 'TryGetValue<TJSONArray>\(''' + K + '''')) then
      Result:= Result + [N];
  end;
end;

/// <summary>True when pList holds pItem (case-insensitive, PowerShell -contains).</summary>
function HasName(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

procedure TDLT5cs1UsagesFormBucketsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1buckets');
  try
    TT5.PutAscii(Fx.P('uFix.pas'), ['unit uFix;', 'interface', 'uses System.SysUtils;', 'type', '  EFix = class(Exception);', 'procedure Run;',
      'implementation', 'procedure Run;', 'begin', '  try', '    raise EFix.Create(''x'');', '  except', '    on E: EFix do ;', '  end;', 'end;', 'end.']);
    var Db: string:= Fx.P('fix.sqlite');
    TT3.Go(Fx, ['index', ExcludeTrailingPathDelimiter(Fx.Work), '--db', Db, '--library-db', 'none']);
    var Raw: string:= TT3.Go(Fx, ['usages', '--name', 'EFix', '--json', '--db', Db]).StdOut;
    var Buckets: TArray<string>:= nil;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Raw);
    try
      if J is TJSONObject then
        for var P: TJSONPair in TJSONObject(J) do
          if P.JsonValue is TJSONArray then
            Buckets:= Buckets + [P.JsonString.Value];
    finally
      J.Free;
    end;
    var Joined: string:= '';
    for var B: string in Buckets do
      Joined:= Joined + B + ',';
    FRec.Add(ID_01, Length(Buckets) >= MIN_BUCKETS, 'buckets: ' + Joined);
    var Form: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.UsagesForm.pas');
    var M: TMatch:= TT5.Cs(Form, '(?s)procedure TDragLintUsagesForm\.ParseUsagesGrouped.*?\nend; // begin');
    FRec.Add(ID_02, M.Success);
    var Missing: TArray<string>:= MissingOf(Buckets, M.Value);
    var MissTxt: string:= '';
    for var S: string in Missing do
      MissTxt:= MissTxt + S + ',';
    FRec.Add(ID_03, Length(Missing) = 0, 'missing: ' + MissTxt);
    FRec.Add(ID_04, HasName(MissingOf(Buckets + ['xp3-bogus-bucket'], M.Value), 'xp3-bogus-bucket'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5cs1UsagesFormBucketsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1UsagesFormBucketsTest.T1UsagesFormBucketsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsagesFormBucketsCheck', [ID_01, ID_02, ID_03, ID_04]);
  TDUnitX.RegisterTestFixture(TDLT5cs1UsagesFormBucketsTest);

end.
