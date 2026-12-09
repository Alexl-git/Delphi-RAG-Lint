unit DLT.T4fs8.MarkerUnusedSharedClosure;

/// <summary>Twin of run_marker_unused_shared_closure.ps1: a dl:ok marker in a unit shared by two index sections (dl:shared SecA, SecB) is judged against the section that holds the clones: a duplicate-code marker written under section B is NOT reported review-marker-unused under section A (the fix), while an unshared marker with no finding and an AST-rule marker on a shared unit are still reported unused (controls).</summary>
/// <remarks>All 7 checks of the runner. The two-section fixture is indexed through a manifest (`index --all --config --only SecA|SecB`); the marker is written by the real `allow --apply` verb into the scratch copy. Every call is a spawned process; no real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_marker_unused_shared_closure.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8MarkerUnusedSharedClosureTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SharedClosureCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  ThingPas = '''
    unit thing; // dl:shared SecA, SecB

    interface

    function Crunch(const ASource: TSourceRec): Boolean;

    implementation

    function Crunch(const ASource: TSourceRec): Boolean;
    var
      LTotal, LScaled: Integer;
      LRatio: Double;
      LTarget: TTarget;
      LBuffer: TStringBuilder;
      LStatus: string;
    begin
      LTotal := LTotal + ComputeWeight(ASource.Alpha, ASource.Beta);
      if LTotal > FUpperBound then LTotal := FUpperBound;
      LScaled := Round(LTotal * FScaleFactor) + FOffsetBase;
      LBuffer.Append(Format('%s=%d', [ASource.Caption, LScaled]));
      if not TryResolveTarget(ASource.Handle, LTarget) then Exit(False);
      LTarget.Rebind(LScaled, FUpperBound - LTotal);
      FHistory.Add(TSample.Create(LTarget.Id, LScaled, Now));
      while FHistory.Count > FRetentionLimit do FHistory.Delete(0);
      LRatio := LScaled / (FUpperBound + FOffsetBase + 1);
      if LRatio < FMinimumRatio then FlagUnderflow(ASource.Caption, LRatio);
      LStatus := DescribeRatio(LRatio, FMinimumRatio, FUpperBound);
      FLogger.Trace('rebind', LStatus, LTarget.Id, LScaled, LRatio);
      LBuffer.Free;
      Result := True;
    end;

    end.
    ''';
  OtherPas = '''
    unit other; // dl:shared SecA, SecB

    interface

    procedure Poke(var B: Integer);

    implementation

    procedure Poke(var B: Integer);
    begin
      B := 1; // dl:ok self-assignment -- planted, no finding on this line
    end;

    end.
    ''';
  APas = '''
    unit a;

    interface

    procedure RunA;

    implementation

    uses
      thing, other, solo;

    procedure RunA;
    var
      N: Integer;
    begin
      thing.Crunch;
      solo.Lonely;
      other.Poke(N);
    end;

    end.
    ''';
  BPas = '''
    unit b;

    interface

    procedure RunB;

    implementation

    uses
      thing, other, solo;

    procedure RunB;
    var
      N: Integer;
    begin
      solo.Lonely;
      other.Poke(N);
      N := N + 1;
    end;

    end.
    ''';
  SoloPas = '''
    unit solo;

    interface

    procedure Lonely; // dl:ok unused-public-symbol -- unshared control

    implementation

    procedure Lonely;
    begin
    end;

    end.
    ''';
  ManifestJson = '''
    {
      "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },
      "indexes": {
        "outDir": "out",
        "sections": [
          { "name": "SecA", "db": "a.sqlite", "include": ["shared", "common", "plain"] },
          { "name": "SecB", "db": "b.sqlite", "include": ["shared", "bside", "plain"] }
        ]
      }
    }
    ''';

function UnusedAt(const pOut, pFile: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pOut, pFile + '[:\w\\/.]*:\d+:\d+[^\r\n]*review-marker-unused', [roIgnoreCase, roMultiLine]);
end;

procedure TDLT4fs8MarkerUnusedSharedClosureTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1SharedClosureCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-markershared');
  try
    var Scr: string:= Fx.Work;
    var Thing: string:= TPath.Combine(Scr, 'shared\thing.pas');
    S8WriteAscii(Thing, ThingPas);
    S8WriteAscii(TPath.Combine(Scr, 'bside\dup.pas'), ThingPas.Replace('unit thing; // dl:shared SecA, SecB', 'unit dup;').Replace('Crunch', 'Crunch2'));
    S8WriteAscii(TPath.Combine(Scr, 'shared\other.pas'), OtherPas);
    S8WriteAscii(TPath.Combine(Scr, 'common\a.pas'), APas);
    S8WriteAscii(TPath.Combine(Scr, 'bside\b.pas'), BPas);
    S8WriteAscii(TPath.Combine(Scr, 'plain\solo.pas'), SoloPas);
    var Cfg: string:= TPath.Combine(Scr, 'manifest.drag-lint.json');
    S8WriteAscii(Cfg, ManifestJson);
    var DbA: string:= TPath.Combine(Scr, 'out\a.sqlite');
    var DbB: string:= TPath.Combine(Scr, 'out\b.sqlite');

    TT3.Go(Fx, ['index', '--all', '--config', Cfg, '--only', 'SecA', '--jobs', '1']);
    TT3.Go(Fx, ['index', '--all', '--config', Cfg, '--only', 'SecB', '--jobs', '1']);
    FRec.Add('0. sanity: both DBs exist', TFile.Exists(DbA) and TFile.Exists(DbB));

    var Pre: string:= TT3.Go(Fx, ['lint-all', '--db', DbB, '--rule', 'duplicate-code']).Both;
    var M: TMatch:= TRegEx.Match(Pre, 'thing\.pas:(\d+):\d+\s+\[\w+\]\s+duplicate-code', [roIgnoreCase, roMultiLine]);
    FRec.Add('0b. sanity: duplicate-code fires on thing.pas under B (no marker yet)', M.Success);
    if M.Success then TT3.Go(Fx, ['allow', Thing, '--fix-line', M.Groups[1].Value, '--fix-rule', 'duplicate-code', '--apply']);
    FRec.Add('0c. sanity: a dl:ok duplicate-code marker was written', S8Match(TFile.ReadAllText(Thing), 'dl:ok duplicate-code@'));

    var OB: string:= TT3.Go(Fx, ['lint-all', '--db', DbB]).Both;
    var OA: string:= TT3.Go(Fx, ['lint-all', '--db', DbA]).Both;
    FRec.Add('1. sanity: under B the duplicate-code finding is suppressed (marker live, not reported unused)', not UnusedAt(OB, 'thing\.pas'));
    FRec.Add('2. FIX: under A the shared-unit marker is NOT reported unused', not UnusedAt(OA, 'thing\.pas'));
    FRec.Add('3. CONTROL: unshared solo.pas marker with no finding is still reported unused (A)', UnusedAt(OA, 'solo\.pas'));
    FRec.Add('4. CONTROL: AST-rule marker on a shared unit is still judged and reported unused (A)', UnusedAt(OA, 'other\.pas'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8MarkerUnusedSharedClosureTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8MarkerUnusedSharedClosureTest.T1SharedClosureCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SharedClosureCheck', ['0. sanity: both DBs exist', '0b. sanity: duplicate-code fires on thing.pas under B (no marker yet)',
    '0c. sanity: a dl:ok duplicate-code marker was written', '1. sanity: under B the duplicate-code finding is suppressed (marker live, not reported unused)',
    '2. FIX: under A the shared-unit marker is NOT reported unused', '3. CONTROL: unshared solo.pas marker with no finding is still reported unused (A)',
    '4. CONTROL: AST-rule marker on a shared unit is still judged and reported unused (A)']);
  TDUnitX.RegisterTestFixture(TDLT4fs8MarkerUnusedSharedClosureTest);

end.
