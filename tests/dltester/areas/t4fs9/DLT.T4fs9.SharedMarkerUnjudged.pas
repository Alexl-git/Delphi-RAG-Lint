unit DLT.T4fs9.SharedMarkerUnjudged;

/// <summary>Twin of run_shared_marker_unjudged.ps1: a closure-dependent dl:ok on a dl:shared unit that a single-index `lint-all` leaves standing is SAID to be unjudged (one stderr note naming --shared-db, counting exactly the one shared closure-dependent marker), not silently passed over; the marker is still not called unused, --json stdout stays parseable, `--shared-db` judges it, the other index and a file-scoped lint print no note.</summary>
/// <remarks>Twin of run_shared_marker_unjudged.ps1. 11 checks as the runner (1:1: 0, 0b, 0c, 1, 7, 2, 3, 4a, 4b, 5, 6, same conditions and order). The scratch tree (thing.pas dl:shared SecA/SecB with a duplicate-code marker whose finding exists only under B, bside\dup.pas, other.pas, a.pas, b.pas, solo.pas) and the two-section manifest are the runner's own, written as ASCII CRLF; two private DBs are indexed with `index --all --config --only` and the marker is written by the engine's own `allow --apply`. No real DB is read. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_shared_marker_unjudged.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9SharedMarkerUnjudgedTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MarkerUnjudgedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Note = 'left unjudged: their rule depends';
  BodyLines: array[0..31] of string = ('', 'interface', '', 'function <FN>(const ASource: TSourceRec): Boolean;', '', 'implementation', '',
    'function <FN>(const ASource: TSourceRec): Boolean;', 'var', '  LTotal, LScaled: Integer;', '  LRatio: Double;', '  LTarget: TTarget;', '  LBuffer: TStringBuilder;', '  LStatus: string;',
    'begin', '  LTotal := LTotal + ComputeWeight(ASource.Alpha, ASource.Beta);', '  if LTotal > FUpperBound then LTotal := FUpperBound;',
    '  LScaled := Round(LTotal * FScaleFactor) + FOffsetBase;', '  LBuffer.Append(Format(''%s=%d'', [ASource.Caption, LScaled]));',
    '  if not TryResolveTarget(ASource.Handle, LTarget) then Exit(False);', '  LTarget.Rebind(LScaled, FUpperBound - LTotal);',
    '  FHistory.Add(TSample.Create(LTarget.Id, LScaled, Now));', '  while FHistory.Count > FRetentionLimit do FHistory.Delete(0);',
    '  LRatio := LScaled / (FUpperBound + FOffsetBase + 1);', '  if LRatio < FMinimumRatio then FlagUnderflow(ASource.Caption, LRatio);',
    '  LStatus := DescribeRatio(LRatio, FMinimumRatio, FUpperBound);', '  FLogger.Trace(''rebind'', LStatus, LTarget.Id, LScaled, LRatio);',
    '  LBuffer.Free;', '  Result := True;', 'end;', '', 'end.');

function CrunchUnit(const pHeader, pFn: string): string;
begin
  Result:= pHeader + string.Join(#13#10, BodyLines).Replace('<FN>', pFn);
end;

function UnusedAt(const pOut, pFile: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pOut, pFile + '[:\w\\/.]*:\d+:\d+[^\r\n]*review-marker-unused', [roIgnoreCase, roMultiLine]);
end;

procedure TDLT4fs9SharedMarkerUnjudgedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-unjudged');
  try
    Fx.Put('shared\thing.pas', CrunchUnit('unit thing; // dl:shared SecA, SecB'#13#10, 'Crunch'));
    Fx.Put('bside\dup.pas', CrunchUnit('unit dup;'#13#10, 'Crunch2'));
    Fx.Put('shared\other.pas', 'unit other; // dl:shared SecA, SecB'#13#10#13#10'interface'#13#10#13#10'procedure Poke(var B: Integer);'#13#10#13#10'implementation'#13#10#13#10 +
      'procedure Poke(var B: Integer);'#13#10'begin'#13#10'  B := 1; // dl:ok self-assignment -- planted, no finding on this line'#13#10'end;'#13#10#13#10'end.');
    Fx.Put('common\a.pas', 'unit a;'#13#10#13#10'interface'#13#10#13#10'procedure RunA;'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  thing, other, solo;'#13#10#13#10 +
      'procedure RunA;'#13#10'var'#13#10'  N: Integer;'#13#10'begin'#13#10'  thing.Crunch;'#13#10'  solo.Lonely;'#13#10'  other.Poke(N);'#13#10'end;'#13#10#13#10'end.');
    Fx.Put('bside\b.pas', 'unit b;'#13#10#13#10'interface'#13#10#13#10'procedure RunB;'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  thing, other, solo;'#13#10#13#10 +
      'procedure RunB;'#13#10'var'#13#10'  N: Integer;'#13#10'begin'#13#10'  solo.Lonely;'#13#10'  other.Poke(N);'#13#10'  N := N + 1;'#13#10'end;'#13#10#13#10'end.');
    Fx.Put('plain\solo.pas', 'unit solo;'#13#10#13#10'interface'#13#10#13#10'procedure Lonely; // dl:ok unused-public-symbol -- unshared control'#13#10#13#10'implementation'#13#10#13#10 +
      'procedure Lonely;'#13#10'begin'#13#10'end;'#13#10#13#10'end.');
    Fx.Put('manifest.drag-lint.json', '{'#13#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#13#10 +
      '  "indexes": {'#13#10'    "outDir": "out",'#13#10'    "sections": ['#13#10'      { "name": "SecA", "db": "a.sqlite", "include": ["shared", "common", "plain"] },'#13#10 +
      '      { "name": "SecB", "db": "b.sqlite", "include": ["shared", "bside", "plain"] }'#13#10'    ]'#13#10'  }'#13#10'}');
    var Cfg: string:= Fx.P('manifest.drag-lint.json');
    var DbA: string:= TT4fDb.Guard(Fx.P('out\a.sqlite'));
    var DbB: string:= TT4fDb.Guard(Fx.P('out\b.sqlite'));
    TT3.Go(Fx, ['index', '--all', '--config', Cfg, '--only', 'SecA', '--jobs', '1']);
    TT3.Go(Fx, ['index', '--all', '--config', Cfg, '--only', 'SecB', '--jobs', '1']);
    FRec.Add('0. sanity: both DBs exist', TFile.Exists(DbA) and TFile.Exists(DbB));

    var Pre: string:= TT3.Go(Fx, ['lint-all', '--db', DbB, '--rule', 'duplicate-code']).Both;
    var M: TMatch:= TRegEx.Match(Pre, 'thing\.pas:(\d+):\d+\s+\[\w+\]\s+duplicate-code', [roIgnoreCase, roMultiLine]);
    FRec.Add('0b. sanity: duplicate-code fires on thing.pas under B (no marker yet)', M.Success);
    if M.Success then
      TT3.Go(Fx, ['allow', Fx.P('shared\thing.pas'), '--fix-line', M.Groups[1].Value, '--fix-rule', 'duplicate-code', '--apply']);
    FRec.Add('0c. sanity: a dl:ok duplicate-code marker was written', TFile.ReadAllText(Fx.P('shared\thing.pas')).Contains('dl:ok duplicate-code@'));

    var RA: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', DbA]);
    var EA: string:= RA.StdErr;
    FRec.Add('1. FIX: lint-all --db A says the marker is left unjudged and names --shared-db', TRegEx.IsMatch(EA, Note, [roIgnoreCase]) and TRegEx.IsMatch(EA, '--shared-db', [roIgnoreCase]), EA);
    FRec.Add('7. CONTROL: exactly the one shared closure-dependent marker is counted', TRegEx.IsMatch(EA, 'lint-all: 1 dl:ok marker\(s\) on dl:shared units ' + Note, [roIgnoreCase]), EA);
    FRec.Add('2. sanity: the marker is still not called unused', not UnusedAt(RA.StdOut, 'thing\.pas'), RA.StdOut);
    var J: string:= TT3.Go(Fx, ['lint-all', '--db', DbA, '--json']).StdOut;
    var JV: TJSONValue:= TJSONObject.ParseJSONValue(J.Trim);
    try
      FRec.Add('3. CONTROL: --json stdout stays parseable', ((JV <> nil) or (J.Trim = '')) and not TRegEx.IsMatch(J, TRegEx.Escape(Note), [roIgnoreCase]));
    finally
      JV.Free;
    end;
    var U: string:= TT3.Go(Fx, ['lint-all', '--db', DbA, '--shared-db', DbB]).Both;
    FRec.Add('4a. CONTROL: --shared-db run has no single-index note', not TRegEx.IsMatch(U, Note, [roIgnoreCase]));
    FRec.Add('4b. CONTROL: --shared-db judged it', TRegEx.IsMatch(U, '--shared-db: 1 marker\(s\) judged across 2 DB\(s\), 0 left unjudged', [roIgnoreCase]), U);
    var B: string:= TT3.Go(Fx, ['lint-all', '--db', DbB]).Both;
    FRec.Add('5. CONTROL: under B the marker is live, no note', not TRegEx.IsMatch(B, Note, [roIgnoreCase]));
    var F: string:= TT3.Go(Fx, ['lint', Fx.P('shared\thing.pas'), '--db', DbA]).Both;
    FRec.Add('6. CONTROL: lint <file> prints no note', not TRegEx.IsMatch(F, Note, [roIgnoreCase]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9SharedMarkerUnjudgedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9SharedMarkerUnjudgedTest.T1MarkerUnjudgedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MarkerUnjudgedCheck', ['0. sanity: both DBs exist', '0b. sanity: duplicate-code fires on thing.pas under B (no marker yet)', '0c. sanity: a dl:ok duplicate-code marker was written',
    '1. FIX: lint-all --db A says the marker is left unjudged and names --shared-db', '7. CONTROL: exactly the one shared closure-dependent marker is counted',
    '2. sanity: the marker is still not called unused', '3. CONTROL: --json stdout stays parseable', '4a. CONTROL: --shared-db run has no single-index note',
    '4b. CONTROL: --shared-db judged it', '5. CONTROL: under B the marker is live, no note', '6. CONTROL: lint <file> prints no note']);
  TDUnitX.RegisterTestFixture(TDLT4fs9SharedMarkerUnjudgedTest);

end.
