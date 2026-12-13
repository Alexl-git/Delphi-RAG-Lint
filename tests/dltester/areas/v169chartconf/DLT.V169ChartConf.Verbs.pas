unit DLT.V169ChartConf.Verbs;

/// <summary>1.69 CHART-CONF (GDK-3), verb level: a fixture with one RESOLVED call (W.Leaf, call_edges certain) and
/// one NAME-ONLY call (W.Over(V) on an overload set, call_edges ambiguous). butterfly and reverse-calltree draw the
/// resolved edge plain and the inferred one dashed + labelled; their JSON carries provenance + confidence on every
/// non-root node (the edge into it).</summary>
/// <remarks>One 2-unit fixture indexed once (in-process engine, --library-db none). Category v169chartconf.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Verb-level provenance tests.</summary>
  [TestFixture]
  [Category('v169chartconf')]
  TDLV169ChartConfVerbsTest = class
  strict private
    FWork: string;
    FDb: string;
    function Run(const pArgs: array of string): string;
  public
    /// <summary>Writes and indexes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>butterfly --format dot: Guess -> Leaf plain, Guess -> Over dashed "inferred 0.50", edge legend.</summary>
    [Test] procedure ButterflyDotMarksInferredEdge;
    /// <summary>butterfly --format json: callee Leaf EXTRACTED 1.0, callee Over INFERRED 0.5.</summary>
    [Test] procedure ButterflyJsonCarriesProvenance;
    /// <summary>reverse-calltree --format json on Over: its caller Guess is INFERRED 0.5.</summary>
    [Test] procedure ReverseCallTreeJsonCarriesProvenance;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir;

const
  GUESS_Q = 'ccaller.Guess';
  LEAF_Q = 'cbase.TWorker.Leaf';
  OVER_Q = 'cbase.TWorker.Over';
  LIB_NONE = 'none';
  KEY_PROV = 'provenance';
  KEY_CONF = 'confidence';
  SCORE_EXTRACTED = 1.0;
  SCORE_AMBIGUOUS = 0.5;
  EPS = 0.001;

function TDLV169ChartConfVerbsTest.Run(const pArgs: array of string): string;
var
  R: TDLRunResult;
begin
  R:= TDLEngine.Run(pArgs, FWork);
  Result:= R.StdOut;
  Assert.AreEqual(0, R.ExitCode, 'exit code; stderr: ' + R.StdErr + ' stdout: ' + R.StdOut);
end;

/// <summary>The child of pNode.callers whose qname is pQName; nil when none.</summary>
function ChildOf(pNode: TJSONObject; const pQName: string): TJSONObject;
var
  Kids: TJSONArray;
begin
  Result:= nil;
  Kids:= pNode.GetValue<TJSONArray>('callers');
  for var V in Kids do
    if (V as TJSONObject).GetValue<string>('qname') = pQName then Exit(V as TJSONObject);
end;

/// <summary>Parses pText (the JSON after any leading note lines) into an object; the caller frees it.</summary>
function ParseDoc(const pText: string): TJSONObject;
begin
  Result:= TJSONObject.ParseJSONValue(pText.Substring(pText.IndexOf('{'))) as TJSONObject;
  Assert.IsNotNull(Result, 'JSON: ' + pText);
end;

procedure TDLV169ChartConfVerbsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169-chartconf');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'cbase.pas'), '''
      unit cbase;

      interface

      type
        TWorker = class
        public
          procedure Leaf;
          procedure Over(A: Integer); overload;
          procedure Over(const S: string); overload;
        end;

      implementation

      procedure TWorker.Leaf;
      begin
      end;

      procedure TWorker.Over(A: Integer);
      begin
      end;

      procedure TWorker.Over(const S: string);
      begin
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'ccaller.pas'), '''
      unit ccaller;

      interface

      uses
        cbase;

      procedure Guess(W: TWorker; V: Variant);

      implementation

      procedure Guess(W: TWorker; V: Variant);
      begin
        W.Leaf;
        W.Over(V);
      end;

      end.
      ''');
  FDb:= TPath.Combine(FWork, 'c.sqlite');
  TDLEngine.Run(['index', Src, '--db', FDb, '--library-db', LIB_NONE, '--quiet'], FWork);
end;

procedure TDLV169ChartConfVerbsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV169ChartConfVerbsTest.ButterflyDotMarksInferredEdge;
begin
  var S:= Run(['butterfly', '--qname', GUESS_Q, '--depth', '2', '--format', 'dot', '--db', FDb]);
  Assert.IsTrue(S.Contains('"' + GUESS_Q + '" -> "' + LEAF_Q + '";'), 'resolved edge plain: ' + S);
  Assert.IsTrue(S.Contains('"' + GUESS_Q + '" -> "' + OVER_Q + '" [label="inferred 0.50"'), S);
  Assert.IsTrue(S.Contains('style=dashed'), S);
  Assert.IsTrue(S.Contains('dashed = inferred'), 'edge legend: ' + S);
end;

procedure TDLV169ChartConfVerbsTest.ButterflyJsonCarriesProvenance;
begin
  var Doc:= ParseDoc(Run(['butterfly', '--qname', GUESS_Q, '--depth', '2', '--format', 'json', '--db', FDb]));
  try
    var Root:= Doc.GetValue<TJSONObject>('callees').GetValue<TJSONObject>('root');
    var Leaf:= ChildOf(Root, LEAF_Q);
    var Over:= ChildOf(Root, OVER_Q);
    Assert.IsNotNull(Leaf, Doc.ToJSON);
    Assert.IsNotNull(Over, Doc.ToJSON);
    Assert.AreEqual('EXTRACTED', Leaf.GetValue<string>(KEY_PROV), Leaf.ToJSON);
    Assert.AreEqual(SCORE_EXTRACTED, Leaf.GetValue<Double>(KEY_CONF), EPS, Leaf.ToJSON);
    Assert.AreEqual('INFERRED', Over.GetValue<string>(KEY_PROV), Over.ToJSON);
    Assert.AreEqual(SCORE_AMBIGUOUS, Over.GetValue<Double>(KEY_CONF), EPS, Over.ToJSON);
  finally
    Doc.Free;
  end;
end;

procedure TDLV169ChartConfVerbsTest.ReverseCallTreeJsonCarriesProvenance;
begin
  { Over is an overload pair: reverse-calltree prints one tree per overload (a JSON array); the guessed edge
    hangs under one of them }
  var S:= Run(['reverse-calltree', '--qname', OVER_Q, '--depth', '2', '--format', 'json', '--db', FDb]);
  var Doc:= TJSONObject.ParseJSONValue(S.Substring(S.IndexOf('['))) as TJSONArray;
  Assert.IsNotNull(Doc, 'JSON array: ' + S);
  try
    var Guess: TJSONObject:= nil;
    for var Tree in Doc do
      if Guess = nil then Guess:= ChildOf((Tree as TJSONObject).GetValue<TJSONObject>('root'), GUESS_Q);
    Assert.IsNotNull(Guess, Doc.ToJSON);
    Assert.AreEqual('INFERRED', Guess.GetValue<string>(KEY_PROV), Guess.ToJSON);
    Assert.AreEqual(SCORE_AMBIGUOUS, Guess.GetValue<Double>(KEY_CONF), EPS, Guess.ToJSON);
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ChartConfVerbsTest);

end.
