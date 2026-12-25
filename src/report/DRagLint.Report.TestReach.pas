unit DRagLint.Report.TestReach;

{ drag-lint 2.8 -- lane RISK28: which routines of an index the DUnitX tests in it reach. The forward twin of `ask tested-by`: that
  one walks from a routine up to the tests, this one from all tests down, over the same call edges and as deep, so it answers for
  every routine at once. A call through an interface or a procedure variable that the index could not resolve is not seen. }

interface

uses
  System.Generics.Collections;

type
  /// <summary>The routines the tests of one index reach.</summary>
  /// <remarks>Reads in the constructor, read-only.</remarks>
  TTestReach = class
  strict private
    FHops: TDictionary<string, Integer>;
    FTests: Integer;
  public
    /// <summary>Walks from every [Test] / [TestCase] method of the index.</summary>
    /// <param name="pDbPath">The index of a test project, or of a project that holds its tests.</param>
    constructor Create(const pDbPath: string);
    destructor Destroy; override;
    /// <summary>How many calls lie between the nearest test and a routine.</summary>
    /// <param name="pRoutine">The qualified name, any case. Overloads share one name and so one answer.</param>
    /// <returns>0 for a test method itself; -1 when no test within TEST_WALK_DEPTH calls was found.</returns>
    function HopsTo(const pRoutine: string): Integer;
    /// <summary>The test methods of the index; 0 = nothing can be said about any routine.</summary>
    property Tests: Integer read FTests;
  end;

const
  /// <summary>The calls followed from a test, as in `ask tested-by`.</summary>
  TEST_WALK_DEPTH = 6;

implementation

uses
  System.SysUtils, DRagLint.Charts.Index;

const
  IDS_PER_QUERY = 500;

constructor TTestReach.Create(const pDbPath: string);
begin
  inherited Create;
  FHops:= TDictionary<string, Integer>.Create;
  var Index:= TChartsIndex.Create(pDbPath);
  var Seen:= TDictionary<Integer, Boolean>.Create;
  try
    { the test method is the nearest declaration at or after the attribute, as tested-by reads it }
    var Rows:= Index.Query('SELECT q.id AS id, q.name AS name FROM (SELECT DISTINCT (SELECT m.id FROM symbols m' + sLineBreak +
      ' WHERE m.file_id = r.file_id AND m.kind IN (''method'',''procedure'',''function'') AND m.start_line >= r.start_line' + sLineBreak +
      ' ORDER BY m.start_line LIMIT 1) AS mid FROM refs r WHERE r.kind = ''attribute'' AND r.name_text IN (''Test'',''TestCase'')) t' + sLineBreak +
      ' JOIN (SELECT id, qualified_name AS name FROM symbols) q ON q.id = t.mid ORDER BY q.id');
    var Frontier: TArray<string>:= [];
    try
      for var R in Rows do
      begin
        Seen.AddOrSetValue(R.I('id'), True);
        FHops.TryAdd(R.S('name').ToLowerInvariant, 0);
        Frontier:= Frontier + [R.S('id')];
      end;
    finally
      Rows.Free;
    end;
    FTests:= Length(Frontier);
    for var Hop:= 1 to TEST_WALK_DEPTH do
    begin
      var Next: TArray<string>:= [];
      var At:= 0;
      while At < Length(Frontier) do
      begin
        Rows:= Index.Query('SELECT DISTINCT s.id AS id, s.qualified_name AS name FROM refs r JOIN call_edges ce ON ce.ref_id = r.id' + sLineBreak +  // dl:ok sql-injection-concat@5459 -- RISK28: the only variable part is a list of integer ids read from the same index
          ' JOIN symbols s ON s.id = ce.target_symbol_id WHERE r.enclosing_symbol_id IN (' +
          string.Join(',', Copy(Frontier, At, IDS_PER_QUERY)) + ') ORDER BY s.id');
        try
          for var R in Rows do
            if Seen.TryAdd(R.I('id'), True) then
            begin
              FHops.TryAdd(R.S('name').ToLowerInvariant, Hop);
              Next:= Next + [R.S('id')];
            end;
        finally
          Rows.Free;
        end;
        Inc(At, IDS_PER_QUERY);
      end;
      Frontier:= Next;
    end;
  finally
    Seen.Free;
    Index.Free;
  end;
end;

destructor TTestReach.Destroy;
begin
  FHops.Free;
  inherited;
end;

function TTestReach.HopsTo(const pRoutine: string): Integer;
begin
  if not FHops.TryGetValue(pRoutine.ToLowerInvariant, Result) then
    Result:= -1;
end;

end.
