unit DLT.V171usagesw.WriteThrough;

/// <summary>`usages --rw` lists `Edt.Binding.Field := X` as a writer of Edt and of Binding, marked write-through, in step with
/// plain `usages`; a direct assignment keeps its row as it was.</summary>
/// <remarks>The fixture unit is in this file; its sites are found by `{ Xn }` anchors. The written member chain also READS the
/// component, so those sites stay readers too (plain `usages` lists them in both groups). A setter is not called by a write
/// through its property. Category v171usagesw.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>Writes through a member chain in `usages --rw`.</summary>
  [TestFixture]
  [Category('v171usagesw')]
  TDLV171WriteThroughTest = class
  strict private
    FDir: string;
    FDb: string;
    function Run(const pArgs: TArray<string>): string;
    function Rows(const pName, pList, pAccess: string): string;
    function PlainLines(const pName, pGroup: string): string;
  public
    /// <summary>Writes and indexes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The five chain writes are writers with access write-through.</summary>
    [Test] procedure ChainWritesAreWriters;
    /// <summary>The plain read and the five chain sites are readers, none of them marked.</summary>
    [Test] procedure PlainReadStaysAReader;
    /// <summary>POSITIVE CONTROL: a direct assignment is a writer without the marker, also on a line that holds both.</summary>
    [Test] procedure DirectWriteKeepsItsForm;
    /// <summary>The intermediate property of the chain is written through as well; its setter is not called.</summary>
    [Test] procedure IntermediatePropertyNotItsSetter;
    /// <summary>The writer lines of --rw are the write lines of plain `usages`.</summary>
    [Test] procedure AgreesWithPlainUsages;
    /// <summary>The text form marks the rows and the note explains the marker.</summary>
    [Test] procedure TextIsMarked;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.WorkDir,
  DLT.Engine;

const
  NL = #13#10;
  MARK = 'write-through';
  THROUGH_ROWS = 5;
  WRITER_ROWS = THROUGH_ROWS + 1; { and the direct write D1 }
  UNIT_NAME = 'uChain.pas';
  SOURCE =
    'unit uChain;' + NL + 'interface' + NL + 'type' + NL +
    '  TInner = class' + NL + '  public' + NL + '    Field: string;' + NL + '    N: Integer;' + NL + '  end;' + NL +
    '  TEdt = class' + NL + '  private' + NL + '    FBinding: TInner;' + NL + '    procedure SetBinding(A: TInner);' + NL +
    '  public' + NL + '    property Binding: TInner read FBinding write SetBinding;' + NL + '  end;' + NL +
    '  TFrm = class' + NL + '    Edt: TEdt;' + NL + '    Other: TEdt;' + NL +
    '    procedure Go(AOther: TFrm);' + NL + '    function Get: string;' + NL + '  end;' + NL +
    'implementation' + NL +
    'procedure TEdt.SetBinding(A: TInner);' + NL + 'begin' + NL + '  FBinding:= A;' + NL + 'end;' + NL +
    'procedure TFrm.Go(AOther: TFrm);' + NL + 'begin' + NL +
    '  Edt.Binding.Field:= ''A''; { W1 }' + NL +
    '  Self.Edt.Binding.Field:= ''B''; { W2 }' + NL +
    '  AOther.Edt.Binding.Field:= ''C''; { W3 }' + NL +
    '  Edt.Binding.N:= Other.Binding.N; { W4 }' + NL +
    '  Edt.Binding.N += 1; { W5 }' + NL +
    '  Edt:= AOther.Other; { D1 }' + NL +
    '  Other.Binding.N:= 3; Other:= nil; { D2 }' + NL +
    '  AOther.Other.Binding:= nil; { S1 }' + NL +
    'end;' + NL +
    'function TFrm.Get: string;' + NL + 'begin' + NL + '  Result:= Edt.Binding.Field; { R1 }' + NL + 'end;' + NL + 'end.' + NL;

procedure TDLV171WriteThroughTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v171usagesw');
  TFile.WriteAllText(TPath.Combine(FDir, UNIT_NAME), SOURCE, TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, 'fx.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', FDir, '--db', FDb], FDir);
  Assert.AreEqual<Integer>(0, R.ExitCode, R.Both);
end;

procedure TDLV171WriteThroughTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function Joined(pLines: TList<Integer>): string;
begin
  pLines.Sort;
  Result:= '';
  for var N: Integer in pLines do Result:= Result + IntToStr(N) + ' ';
end;

{ The lines that carry the anchors, sorted, as one text. }
function LinesAt(const pAnchors: array of string): string;
begin
  var Text: TArray<string>:= SOURCE.Split([NL]);
  var Found: TList<Integer>:= TList<Integer>.Create;
  try
    for var A: string in pAnchors do
      for var I: Integer:= 0 to High(Text) do
        if Text[I].Contains('{ ' + A + ' }') then Found.Add(I + 1);
    Assert.AreEqual<Integer>(Length(pAnchors), Found.Count, 'anchors');
    Result:= Joined(Found);
  finally
    Found.Free;
  end;
end;

function TDLV171WriteThroughTest.Run(const pArgs: TArray<string>): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(pArgs, FDir);
  Assert.AreEqual<Integer>(0, R.ExitCode, R.Both);
  Result:= R.StdOut;
end;

{ The sorted lines of one list of the first --rw target, rows with access = pAccess only. }
function TDLV171WriteThroughTest.Rows(const pName, pList, pAccess: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run(['usages', '--name', pName, '--rw', '--json', '--db', FDb]));
  var Found: TList<Integer>:= TList<Integer>.Create;
  try
    for var V: TJSONValue in Doc.GetValue<TJSONArray>('targets[0].' + pList) do
      if V.GetValue<string>('access', '') = pAccess then Found.Add(V.GetValue<Integer>('line'));
    Result:= Joined(Found);
  finally
    Found.Free;
    Doc.Free;
  end;
end;

{ The sorted distinct lines of one group of plain `usages`. }
function TDLV171WriteThroughTest.PlainLines(const pName, pGroup: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run(['usages', '--name', pName, '--json', '--db', FDb]));
  var Found: TList<Integer>:= TList<Integer>.Create;
  try
    for var V: TJSONValue in Doc.GetValue<TJSONArray>(pGroup) do
      if not Found.Contains(V.GetValue<Integer>('line')) then Found.Add(V.GetValue<Integer>('line'));
    Result:= Joined(Found);
  finally
    Found.Free;
    Doc.Free;
  end;
end;

procedure TDLV171WriteThroughTest.ChainWritesAreWriters;
begin
  Assert.AreEqual(LinesAt(['W1', 'W2', 'W3', 'W4', 'W5']), Rows('TFrm.Edt', 'writers', MARK));
end;

procedure TDLV171WriteThroughTest.PlainReadStaysAReader;
begin
  Assert.AreEqual(LinesAt(['W1', 'W2', 'W3', 'W4', 'W5', 'R1']), Rows('TFrm.Edt', 'readers', ''));
  Assert.AreEqual('', Rows('TFrm.Edt', 'readers', MARK));
end;

procedure TDLV171WriteThroughTest.DirectWriteKeepsItsForm;
begin
  Assert.AreEqual(LinesAt(['D1']), Rows('TFrm.Edt', 'writers', ''));
  Assert.AreEqual(LinesAt(['D2']), Rows('TFrm.Other', 'writers', ''), 'a line with both is listed once, as the direct write');
  Assert.AreEqual(LinesAt(['S1']), Rows('TFrm.Other', 'writers', MARK), 'the property assignment changes the object Other holds');
end;

procedure TDLV171WriteThroughTest.IntermediatePropertyNotItsSetter;
begin
  Assert.AreEqual(LinesAt(['W1', 'W2', 'W3', 'W4', 'W5', 'D2']), Rows('TEdt.Binding', 'writers', MARK));
  Assert.AreEqual(LinesAt(['S1']), Rows('TEdt.SetBinding', 'writers', ''));
  Assert.AreEqual('', Rows('TEdt.SetBinding', 'writers', MARK), 'a write through the property does not call the setter');
end;

procedure TDLV171WriteThroughTest.AgreesWithPlainUsages;
begin
  Assert.AreEqual(LinesAt(['W1', 'W2', 'W3', 'W4', 'W5', 'D1']), PlainLines('Edt', 'writes'));
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run(['usages', '--name', 'TFrm.Edt', '--rw', '--json', '--db', FDb]));
  try
    Assert.AreEqual<Integer>(WRITER_ROWS, Doc.GetValue<Integer>('targets[0].totals.writers'));
  finally
    Doc.Free;
  end;
end;

procedure TDLV171WriteThroughTest.TextIsMarked;
begin
  var Text: string:= Run(['usages', '--name', 'TFrm.Edt', '--rw', '--db', FDb]);
  Assert.Contains(Text, Format('writers (%d):', [WRITER_ROWS]));
  Assert.AreEqual<Integer>(THROUGH_ROWS, TRegEx.Matches(Text, '\]  \[write-through\]\r?$', [roMultiLine]).Count, Text);
  Assert.IsTrue(TRegEx.IsMatch(Text, '(?m)^note: .*write-through'), Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171WriteThroughTest);

end.