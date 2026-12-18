unit DLT.T170cf.V167MarkerFix;

/// <summary>Twin of run_v167_MARKER_FIX.ps1 (1.67 lane MARKER-FIX, G1 + G3 of the 1.68 verify lane report). G1: review-marker-unused judged a `dl:ok unit-used-by-no-unit` on a dl:shared unit (Shr.pas, shared by FxA and FxB; UB of FxB uses it, UA of FxA does not) as stale even under --shared-db; with the peer union the finding is LIVE in A so the marker is not stale (R1, R1b, R2, R6, R4), a header naming one project is not shared and the stale hint stays (R5), and a marker whose finding is gone in every project IS reported (R3, positive control). G3: `shared-unit --add-project A --add-project B` keeps both projects (dry run lists both and writes nothing, --apply writes `dl:shared P1, P2`, a repeat is a no-op, a single --add-project still appends).</summary>
/// <remarks>The runner's Check count (14) = the test count, 1:1; the fixtures are the runner's here-strings written as ASCII CRLF files. The engine is spawned or hosted as TT3.Go decides (index, lint-all, shared-unit); the scratch folder is a TC4Fx run-root folder. Category t170cf.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_MARKER_FIX.ps1 twin.</summary>
  [TestFixture]
  [Category('t170cf')]
  TDLT170cfV167MarkerFixTest = class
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
    procedure T170cfMarker_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  IDS: array[0..13] of string = (
    '0. sanity: both DBs exist',
    '0b. control: in A the marker is accounted locally (finding live there): no hint',
    'R1. --db B --shared-db A (narrowed): marker is NOT stale (live in A)',
    'R1b. run says it judged the marker',
    'R2. full run (no --rule): marker is NOT stale',
    'R6. reverse direction (--db A --shared-db B): no stale hint',
    'R4. no --shared-db: no stale hint (left unjudged, not called stale)',
    'R5. header listing ONE project is not shared: peer not consulted, plain stale hint stays (refusal pinned)',
    'R3. positive control: finding gone everywhere -> hint IS reported',
    'G3a. dry run lists both projects',
    'G3b. dry run wrote nothing',
    'G3c. --apply writes `dl:shared P1, P2`',
    'G3d. repeat is a no-op (was_added false)',
    'G3e. single --add-project still works (appends P3)');

  HDR_TWO = ' // dl:shared FxA, FxB';
  HDR_ONE = ' // dl:shared FxB';
  RULES_BOTH = 'review-marker-unused,unit-used-by-no-unit';

function Run(pFx: TC4Fx; const pArgs: array of string): string;
begin
  Result:= TT3.Go(pFx, pArgs, False).Both;
end;

function Hint(const pOut: string): Boolean;
begin
  Result:= TT4cs6.Rx(pOut, '(?im)Shr\.pas[:\w\/.]*:\d+:\d+[^\r\n]*review-marker-unused');
end;

function ShrText(const pHeader: string): string;
begin
  Result:= TT4cs6.Src(['unit Shr;' + pHeader + '  // dl:ok unit-used-by-no-unit@b55b -- fixture', '', 'interface', '', 'procedure ShrProc;', '',
    'implementation', '', 'procedure ShrProc;', 'begin', 'end;', '', 'end.']);
end;

function UaText(pUsesShr: Boolean): string;
begin
  Result:= (if pUsesShr then TT4cs6.Src(['unit UA;', '', 'interface', '', 'procedure AProc;', '', 'implementation', '', 'uses Shr;', '', 'procedure AProc;', 'begin', '  ShrProc;', 'end;', '', 'end.'])
    else TT4cs6.Src(['unit UA;', '', 'interface', '', 'procedure AProc;', '', 'implementation', '', 'procedure AProc;', 'begin', 'end;', '', 'end.']));
end;

procedure TDLT170cfV167MarkerFixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170cfmf');
  try
    Fx.Put('shared\Shr.pas', ShrText(HDR_TWO));
    Fx.Put('a\UA.pas', UaText(False));
    Fx.Put('b\UB.pas', TT4cs6.Src(['unit UB;', '', 'interface', '', 'procedure BProc;', '', 'implementation', '', 'uses Shr;', '', 'procedure BProc;', 'begin', '  ShrProc;', 'end;', '', 'end.']));
    Fx.Put('a\FxA.dpr', TT4cs6.Src(['program FxA;', '', 'uses', '  UA in ''UA.pas'',', '  Shr in ''..\shared\Shr.pas'';', '', 'begin', '  AProc;', 'end.']));
    Fx.Put('b\FxB.dpr', TT4cs6.Src(['program FxB;', '', 'uses', '  UB in ''UB.pas'',', '  Shr in ''..\shared\Shr.pas'';', '', 'begin', '  BProc;', 'end.']));
    TDirectory.CreateDirectory(Fx.P('out'));
    var DbA: string:= Fx.P('out\a.sqlite');
    var DbB: string:= Fx.P('out\b.sqlite');
    var Reindex: TProc:= procedure
      begin
        Run(Fx, ['index', '--project', Fx.P('a\FxA.dpr'), '--db', DbA]);
        Run(Fx, ['index', '--project', Fx.P('b\FxB.dpr'), '--db', DbB]);
      end;
    Reindex();
    FRec.Add(IDS[0], FileExists(DbA) and FileExists(DbB), '');
    var Ctl: string:= Run(Fx, ['lint-all', '--db', DbA, '--rule', 'unit-used-by-no-unit']);
    FRec.Add(IDS[1], not Hint(Ctl), Ctl);
    var R1: string:= Run(Fx, ['lint-all', '--db', DbB, '--shared-db', DbA, '--rule', RULES_BOTH]);
    FRec.Add(IDS[2], not Hint(R1), R1);
    FRec.Add(IDS[3], TT4cs6.Rx(R1, '(?im)--shared-db: [1-9]\d* marker\(s\) judged'), R1);
    var R2: string:= Run(Fx, ['lint-all', '--db', DbB, '--shared-db', DbA]);
    FRec.Add(IDS[4], not Hint(R2), R2);
    var R6: string:= Run(Fx, ['lint-all', '--db', DbA, '--shared-db', DbB, '--rule', RULES_BOTH]);
    FRec.Add(IDS[5], not Hint(R6), R6);
    var R4: string:= Run(Fx, ['lint-all', '--db', DbB, '--rule', RULES_BOTH]);
    FRec.Add(IDS[6], not Hint(R4), R4);
    // R5 header naming ONE project: no peer union (needs >= 2 listed names); the ordinary stale hint stands
    Fx.Put('shared\Shr.pas', ShrText(HDR_ONE));
    Reindex();
    var R5: string:= Run(Fx, ['lint-all', '--db', DbB, '--shared-db', DbA, '--rule', RULES_BOTH]);
    FRec.Add(IDS[7], Hint(R5), R5);
    // R3 positive control: the finding is gone in every project -> marker really is stale -> hint reported
    Fx.Put('shared\Shr.pas', ShrText(HDR_TWO));
    Fx.Put('a\UA.pas', UaText(True));
    Reindex();
    var R3: string:= Run(Fx, ['lint-all', '--db', DbB, '--shared-db', DbA, '--rule', RULES_BOTH]);
    FRec.Add(IDS[8], Hint(R3), R3);
    // G3: --add-project repeatable
    var G: string:= Fx.P('shared\G3.pas');
    Fx.Put('shared\G3.pas', TT4cs6.Src(['unit G3;', '', 'interface', '', 'implementation', '', 'end.']));
    var J: string:= Run(Fx, ['shared-unit', '--in', G, '--add-project', 'P1', '--add-project', 'P2', '--json']);
    var Jo: TJSONValue:= TT4cs6.Json(J);
    try
      var Ps: TArray<string>:= C4Strs(Jo, 'projects');
      var HasP1: Boolean:= False;
      var HasP2: Boolean:= False;
      for var P: string in Ps do
      begin
        HasP1:= HasP1 or SameText(P, 'P1');
        HasP2:= HasP2 or SameText(P, 'P2');
      end;
      FRec.Add(IDS[9], (Jo <> nil) and HasP1 and HasP2, J.Trim);
    finally
      Jo.Free;
    end;
    FRec.Add(IDS[10], not TT4cs6.Rx(TFile.ReadAllText(G, TEncoding.ASCII), 'dl:shared'), '');
    Run(Fx, ['shared-unit', '--in', G, '--add-project', 'P1', '--add-project', 'P2', '--apply']);
    FRec.Add(IDS[11], TT4cs6.Rx(TFile.ReadAllText(G, TEncoding.ASCII), 'dl:shared P1, P2'), '');
    var Again: string:= Run(Fx, ['shared-unit', '--in', G, '--add-project', 'P1', '--add-project', 'P2', '--apply', '--json']);
    var Ao: TJSONValue:= TT4cs6.Json(Again);
    try
      FRec.Add(IDS[12], (Ao <> nil) and (Ao.FindValue('was_added') is TJSONFalse), Again);
    finally
      Ao.Free;
    end;
    Run(Fx, ['shared-unit', '--in', G, '--add-project', 'P3', '--apply']);
    FRec.Add(IDS[13], TT4cs6.Rx(TFile.ReadAllText(G, TEncoding.ASCII), 'dl:shared P1, P2, P3'), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT170cfV167MarkerFixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170cfV167MarkerFixTest.T170cfMarker_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170cfMarker_Check', IDS);
  TDUnitX.RegisterTestFixture(TDLT170cfV167MarkerFixTest);

end.
