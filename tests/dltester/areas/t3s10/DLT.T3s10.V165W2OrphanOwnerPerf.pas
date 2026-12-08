unit DLT.T3s10.V165W2OrphanOwnerPerf;

/// <summary>Twin of run_v165_W2_orphan_owner_perf.ps1 (1.65 EXT165-W2, FOLD-STORE finding 6): ClassBodyOrphanOwner looked up the owner of every classBodyOrphan node by scanning ALL symbols collected so far, so a unit with many orphan bodies whose preceding type is NOT a class (`T1 = Integer; protected F1: Byte; end;`) parsed in quadratic time. Row checks (GR11): a conditional class header's orphan members are parented to their class, the class range ends with the orphan body, an orphan after an alias keeps its field at unit level. Perf check: the SLOW shape (orphan after an alias) against the FAST shape (orphan after a forward class), same block count (40000), generated at run time; slow/fast must stay below 1.5.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3); the index time is the `Done. Files: ..., Ns,` figure of the engine summary, as the runner reads it (the stopwatch when the line has none). The ratio check compares two timings of the same machine in the same moment; a heavily loaded machine can still move it, as it can the runner. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_W2_orphan_owner_perf.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165W2OrphanOwnerPerfTest = class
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
    procedure T1W2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Diagnostics,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  FIXTURE_REL = 'tests\fixtures\v165\w2-orphan-owner';
  BLOCKS = 40000;
  MAX_RATIO = 1.5;
  NO_FAST_RATIO = 99;
  ID_PARENT = 'GR11 orphan member parented to its class';
  ID_RANGE = 'GR11 class range ends with the orphan body';
  ID_ALIAS = 'orphan after an alias keeps its field at unit level';
  ID_PERF = 'orphan owner lookup not quadratic (slow/fast < 1.5)';
  QUERY = 'SELECT s.kind AS k, s.qualified_name AS q, s.end_line AS el, p.qualified_name AS pq FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id';

/// <summary>The runner's Sym: the row number of a qualified name, -1 unless exactly one row matches (the runner returns $null).</summary>
function SymRow(const pRows: TTwinRows; const pName: string): Integer;
begin
  var Hits: TArray<Integer>:= pRows.Idx(['q', pName]);
  Result:= (if Length(Hits) = 1 then Hits[0] else -1);
end;

/// <summary>The runner's New-OrphanUnit: uBig.pas with BLOCKS blocks `Tk=Shape;protected Fk:Byte;end;`.</summary>
procedure NewOrphanUnit(pFx: TC4Fx; const pDir, pShape: string);
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit uBig;'#13#10'interface'#13#10'type'#13#10);
    for var K: Integer:= 0 to BLOCKS - 1 do
      Sb.Append('T').Append(K).Append('=').Append(pShape).Append(';protected F').Append(K).Append(':Byte;end;'#13#10);
    Sb.Append('implementation'#13#10'end.'#13#10);
    TDirectory.CreateDirectory(pFx.P(pDir));
    TFile.WriteAllText(pFx.P(pDir + '\uBig.pas'), Sb.ToString, TEncoding.ASCII);
  finally
    Sb.Free;
  end;
end;

/// <summary>The runner's Get-IndexSeconds: the seconds of the engine's "Done. Files:" line, the stopwatch when the line has none.</summary>
function IndexSeconds(pFx: TC4Fx; const pDir, pDb: string): Double;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  var Txt: string:= TT3.Go(pFx, ['index', pFx.P(pDir), '--db', pDb]).Both;
  Sw.Stop;
  Result:= Sw.Elapsed.TotalSeconds;
  var Done: string:= '';
  for var L: string in Txt.Replace(#13#10, #10).Split([#10]) do
    if L.StartsWith('Done. Files:') then
      Done:= L;
  var M: TMatch:= TRegEx.Match(Done, ', ([0-9.]+)s,');
  if M.Success then
    Result:= StrToFloat(M.Groups[1].Value, TFormatSettings.Invariant);
end;

procedure TDLT3s10V165W2OrphanOwnerPerfTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10w2');
  try
    Fx.CopyFixture(FIXTURE_REL, 'rows');
    var Db: string:= Fx.P('rows.sqlite');
    TT3.Go(Fx, ['index', Fx.P('rows'), '--db', Db]);
    var S: TTwinRows:= TT3.Sql(Fx, Db, QUERY);
    var Fc: Integer:= SymRow(S, 'uOrph.TC.FC');
    FRec.Add(ID_PARENT, (Fc >= 0) and SameText(S.Cell(Fc, 'pq'), 'uOrph.TC'), 'got=' + (if Fc >= 0 then S.Cell(Fc, 'pq') else 'no row'));
    var Tc: Integer:= SymRow(S, 'uOrph.TC');
    FRec.Add(ID_RANGE, (Tc >= 0) and (S.Cell(Tc, 'el') = '19'), 'got=' + (if Tc >= 0 then S.Cell(Tc, 'el') else 'no row'));
    var Fa: Integer:= SymRow(S, 'uOrph.FA');
    FRec.Add(ID_ALIAS, (Fa >= 0) and SameText(S.Cell(Fa, 'pq'), 'uOrph'), 'got=' + (if Fa >= 0 then S.Cell(Fa, 'pq') else 'no row'));

    NewOrphanUnit(Fx, 'slow', 'Integer');
    NewOrphanUnit(Fx, 'fast', 'class');
    var TSlow: Double:= IndexSeconds(Fx, 'slow', Fx.P('slow.sqlite'));
    var TFast: Double:= IndexSeconds(Fx, 'fast', Fx.P('fast.sqlite'));
    var Ratio: Double:= (if TFast > 0 then TSlow / TFast else NO_FAST_RATIO);
    FRec.Add(ID_PERF, Ratio < MAX_RATIO, Format('slow=%.2fs fast=%.2fs ratio=%.2f', [TSlow, TFast, Ratio], TFormatSettings.Invariant));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165W2OrphanOwnerPerfTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165W2OrphanOwnerPerfTest.T1W2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1W2Check', [ID_PARENT, ID_RANGE, ID_ALIAS, ID_PERF]);
  TDUnitX.RegisterTestFixture(TDLT3s10V165W2OrphanOwnerPerfTest);

end.