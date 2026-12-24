unit DLT.V260doctwice26.ApplyTwice;

/// <summary>DOCTWICE26: `document --apply` run twice leaves the bytes of the first run, also when the comment holds empty tags.</summary>
/// <remarks>Category v260doctwice26. Up to 2.5.0 an empty returns tag counted as hand-written when the facts block was
/// rendered (a `Returns:` line was added) and as blank when the tag was written (it was filled), so the second run took
/// the line out again. Every test writes its own source tree and removes it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One function and one procedure below the same comment, documented twice.</summary>
  [TestFixture]
  [Category('v260doctwice26')]
  TDLV260Doctwice26ApplyTwiceTest = class
  strict private
    FWork: string;
    FSrc : string;
    FDb  : string;
    FUnit: string;
    procedure Index;
    procedure Document;
    procedure Prepare(const pComment: string);
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Run 1 writes the facts block; run 2, on the same index and after a reindex, changes no byte.</summary>
    /// <param name="pComment">The comment above both routines; `|` separates its lines, '' = none.</param>
    [Test]
    [TestCase('returns', '/// <returns></returns>', '~')]
    [TestCase('returns over two lines', '/// <returns>|/// </returns>', '~')]
    [TestCase('returns with a space', '/// <returns> </returns>', '~')]
    [TestCase('param', '/// <param name="pA"></param>', '~')]
    [TestCase('remarks', '/// <remarks></remarks>', '~')]
    [TestCase('summary', '/// <summary></summary>', '~')]
    [TestCase('summary + returns', '/// <summary></summary>|/// <returns></returns>', '~')]
    [TestCase('param + returns', '/// <param name="pA"></param>|/// <returns></returns>', '~')]
    [TestCase('returns + remarks', '/// <returns></returns>|/// <remarks></remarks>', '~')]
    [TestCase('all four', '/// <summary></summary>|/// <param name="pA"></param>|/// <returns></returns>|/// <remarks></remarks>', '~')]
    [TestCase('returns beside an example', '/// <example>Foo</example>|/// <returns></returns>', '~')]
    [TestCase('control: hand text only', '/// <summary>Hand text.</summary>', '~')]
    [TestCase('control: no comment', '', '~')]
    procedure SecondRunChangesNothing(const pComment: string);
    /// <summary>Hand-written text beside an empty returns tag survives both runs, and the second changes no byte.</summary>
    [Test] procedure HandTextSurvives;
    /// <summary>The mined value stands in the filled returns tag only, not in a `Returns:` fact line as well.</summary>
    [Test] procedure EmptyReturnsIsFilledOnce;
    /// <summary>Control: a returns tag with hand-written text keeps it, and the mined value goes to the fact line, in both runs.</summary>
    [Test] procedure HandReturnsKeepsFactLine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  NL = #13#10;
  AUTO_BLOCK = 'drag-lint:auto BEGIN';
  FACT_LINE = '<para>Returns: pA + 1</para>';
  PROG = 'program ProjT;' + NL + 'uses' + NL + '  uTwice in ''uTwice.pas'';' + NL + 'begin' + NL + 'end.' + NL;
  CODE = 'unit uTwice;' + NL + 'interface' + NL + '%0:sfunction NextOf(pA: Integer): Integer;' + NL + '%0:sprocedure Show(pA: Integer);' + NL +
    'implementation' + NL + 'function NextOf(pA: Integer): Integer;' + NL + 'begin' + NL + '  Result:= pA + 1;' + NL + 'end;' + NL +
    'procedure Show(pA: Integer);' + NL + 'begin' + NL + '  WriteLn(NextOf(pA));' + NL + 'end;' + NL + 'end.' + NL;

procedure TDLV260Doctwice26ApplyTwiceTest.Setup;
begin
  FWork:= TD1.NewWork('v260doctwice26', FSrc);
  FDb  := TPath.Combine(FWork, 'a.sqlite');
  FUnit:= TPath.Combine(FSrc, 'uTwice.pas');
end;

procedure TDLV260Doctwice26ApplyTwiceTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV260Doctwice26ApplyTwiceTest.Index;
begin
  Assert.AreEqual(0, TD1.Spawn(['index', '--project', TPath.Combine(FSrc, 'ProjT.dpr'), '--db', FDb], FWork).ExitCode, 'index');
end;

procedure TDLV260Doctwice26ApplyTwiceTest.Document;
begin
  Assert.AreEqual(0, TD1.Spawn(['document', '--unit', FUnit, '--db', FDb, '--apply'], FWork).ExitCode, 'document --apply');
end;

{ Writes the unit with pComment above both routines, indexes it and documents it once. }
procedure TDLV260Doctwice26ApplyTwiceTest.Prepare(const pComment: string);
begin
  var Above: string:= pComment.Replace('|', NL);
  if Above <> '' then
  begin
    Above:= Above + NL;
  end;
  TD1.Put(TPath.Combine(FSrc, 'ProjT.dpr'), PROG);
  TD1.Put(FUnit, Format(CODE, [Above]));
  Index;
  Document;
  Assert.Contains(TD1.Get(FUnit), AUTO_BLOCK, 'precondition: run 1 wrote a facts block');
end;

procedure TDLV260Doctwice26ApplyTwiceTest.SecondRunChangesNothing(const pComment: string);
begin
  Prepare(pComment);
  var First: string:= TD1.Get(FUnit);
  Document;
  Assert.AreEqual(First, TD1.Get(FUnit), 'run 2 on the same index');
  Index;
  Document;
  Assert.AreEqual(First, TD1.Get(FUnit), 'run 3 after a reindex');
end;

procedure TDLV260Doctwice26ApplyTwiceTest.HandTextSurvives;
begin
  Prepare('/// <summary>Hand summary.</summary>|/// <param name="pA">Hand param.</param>|/// <returns></returns>|/// <remarks>Hand remark.</remarks>');
  var First: string:= TD1.Get(FUnit);
  for var Text: string in ['Hand summary.', 'Hand param.', 'Hand remark.'] do
  begin
    Assert.AreEqual(2, Integer(Length(First.Split([Text])) - 1), Text + ' above both routines after run 1');
  end;
  Document;
  Assert.AreEqual(First, TD1.Get(FUnit), 'run 2');
end;

procedure TDLV260Doctwice26ApplyTwiceTest.EmptyReturnsIsFilledOnce;
begin
  Prepare('/// <returns></returns>');
  var Block: string:= TD1.DocBlock(TD1.Get(FUnit), 'NextOf');
  Assert.Contains(Block, 'Observed: pA + 1', 'the tag is filled');
  Assert.DoesNotContain(Block, FACT_LINE, 'not repeated as a fact line');
end;

procedure TDLV260Doctwice26ApplyTwiceTest.HandReturnsKeepsFactLine;
begin
  Prepare('/// <returns>Hand returns.</returns>');
  var First: string:= TD1.Get(FUnit);
  var Block: string:= TD1.DocBlock(First, 'NextOf');
  Assert.Contains(Block, '<returns>Hand returns.</returns>', 'the hand text stays');
  Assert.Contains(Block, FACT_LINE, 'the mined value is a fact line');
  Document;
  Assert.AreEqual(First, TD1.Get(FUnit), 'run 2');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260Doctwice26ApplyTwiceTest);

end.
