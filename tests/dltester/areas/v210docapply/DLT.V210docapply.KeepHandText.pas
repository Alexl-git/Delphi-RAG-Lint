unit DLT.V210docapply.KeepHandText;

/// <summary>`document --apply` keeps hand-written doc text: a declaration with two hand-written &lt;remarks&gt; is left
/// byte-identical (the engine keeps one &lt;remarks&gt; and would drop the other), while a stale engine-owned facts block
/// beside hand text IS refreshed (positive control).</summary>
/// <remarks>Category v210docapply. Every case works in its own folder and removes it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Hand-written doc text survives `document --unit --apply`; engine-owned text is refreshed.</summary>
  [TestFixture]
  [Category('v210docapply')]
  TDLV210DocApplyTest = class
  public
    /// <summary>Two hand-written &lt;remarks&gt; on a declaration that has facts: the block is byte-identical after
    /// --apply, and stderr names the skipped declaration.</summary>
    [Test] procedure TwoHandRemarksWithFactsUntouched;
    /// <summary>Two hand-written &lt;remarks&gt; on a declaration without facts: the block is byte-identical.</summary>
    [Test] procedure TwoHandRemarksNoFactsUntouched;
    /// <summary>Positive control: a stale managed block beside hand text is refreshed, the hand text (summary,
    /// multi-line param after the remarks, one hand &lt;remarks&gt;) survives and a second run writes nothing.</summary>
    [Test] procedure StaleManagedBlockRefreshed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.WorkDir,
  DLT.Engine;

const
  SECOND_REMARK = 'Second hand remarks KEEPME on one line.';

/// <summary>The fixture unit: Bar (two hand remarks, calls Baz), Lone (two hand remarks, no facts), Qux (stale managed
/// block, hand summary, one hand remarks prose line, multi-line param after the remarks).</summary>
function FixtureLines: TArray<string>;
begin
  Result:= [
    'unit uDocKeep;',
    '',
    'interface',
    '',
    'type',
    '  TFoo = class',
    '  public',
    '    /// <summary>Hand summary of Bar.</summary>',
    '    /// <param name="A">Hand param A.</param>',
    '    /// <returns>Hand returns.</returns>',
    '    /// <remarks>First hand remarks, line one',
    '    /// and line two.</remarks>',
    '    /// <remarks>' + SECOND_REMARK + '</remarks>',
    '    function Bar(A: Integer): Integer;',
    '    /// <remarks>Lone first remarks.</remarks>',
    '    /// <remarks>Lone second remarks KEEPLONE.</remarks>',
    '    procedure Lone;',
    '    /// <summary>Hand summary of Qux.</summary>',
    '    /// <param name="A">Hand param A of Qux.</param>',
    '    /// <remarks>',
    '    /// Hand prose of Qux KEEPQUX.',
    '    /// <!-- drag-lint:auto BEGIN -->',
    '    /// <para>Calls: uDocKeep.TFoo.Lone</para>',
    '    /// <!-- drag-lint:auto END -->',
    '    /// </remarks>',
    '    /// <param name="B">Hand param B after the remarks,',
    '    /// continued KEEPB.</param>',
    '    function Qux(A: Integer; const B: string = ''''): Integer;',
    '    function Baz(A: Integer): Integer;',
    '  end;',
    '',
    'implementation',
    '',
    'function TFoo.Bar(A: Integer): Integer;',
    'begin',
    '  Result := Baz(A);',
    'end;',
    '',
    'procedure TFoo.Lone;',
    'begin',
    'end;',
    '',
    'function TFoo.Qux(A: Integer; const B: string): Integer;',
    'begin',
    '  Result := Baz(A) + Length(B);',
    'end;',
    '',
    'function TFoo.Baz(A: Integer): Integer;',
    'begin',
    '  Result := A + 1;',
    'end;',
    '',
    'end.'];
end;

/// <summary>The contiguous /// lines directly above the first line that starts (after blanks) with pDecl, CRLF-joined.</summary>
function BlockAbove(const pText, pDecl: string): string;
begin
  Result:= '';
  var LLines: TArray<string>:= pText.Split([#13#10]);
  for var I: Integer:= 0 to High(LLines) do
    if LLines[I].TrimLeft.StartsWith(pDecl) then
    begin
      var J: Integer:= I - 1;
      while (J >= 0) and LLines[J].TrimLeft.StartsWith('///') do
      begin
        Result:= LLines[J] + (if Result = '' then '' else #13#10 + Result);
        Dec(J);
      end;
      Exit;
    end;
end;

/// <summary>Writes the fixture, indexes it, runs `document --unit --apply` pRuns times; returns the text before and after
/// and the stderr of the first run.</summary>
procedure RunDocument(pRuns: Integer; out pBefore, pAfter, pErr: string; out pSecondOut: string);
begin
  var LDir: string:= TDLWorkDir.New('v210docapply');
  try
    var LFile: string:= TPath.Combine(LDir, 'uDocKeep.pas');
    var LDb: string:= TPath.Combine(LDir, 'fx.sqlite');
    pBefore:= string.Join(#13#10, FixtureLines) + #13#10;
    TFile.WriteAllText(LFile, pBefore, TEncoding.ASCII);
    pErr:= '';
    pSecondOut:= '';
    for var N: Integer:= 1 to pRuns do
    begin
      var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
      Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
      var LDoc: TDLRunResult:= TDLEngine.Run(['document', '--unit', LFile, '--db', LDb, '--apply', '--no-backup'], LDir);
      Assert.AreEqual(0, LDoc.ExitCode, 'document: ' + LDoc.Both);
      if N = 1 then pErr:= LDoc.StdErr else pSecondOut:= LDoc.Both;
    end;
    pAfter:= TFile.ReadAllText(LFile, TEncoding.ASCII);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLV210DocApplyTest.TwoHandRemarksWithFactsUntouched;
begin
  var LBefore, LAfter, LErr, LOut: string;
  RunDocument(1, LBefore, LAfter, LErr, LOut);
  var LWant: string:= BlockAbove(LBefore, 'function Bar(');
  Assert.IsTrue(LWant.Contains(SECOND_REMARK), 'fixture: Bar carries the second remarks');
  Assert.AreEqual(LWant, BlockAbove(LAfter, 'function Bar('), 'Bar''s hand-written block is byte-identical after --apply');
  Assert.IsTrue(LErr.Contains('TFoo.Bar') and LErr.Contains('<remarks>'), 'stderr names the skipped declaration: ' + LErr);
end;

procedure TDLV210DocApplyTest.TwoHandRemarksNoFactsUntouched;
begin
  var LBefore, LAfter, LErr, LOut: string;
  RunDocument(1, LBefore, LAfter, LErr, LOut);
  Assert.AreEqual(BlockAbove(LBefore, 'procedure Lone;'), BlockAbove(LAfter, 'procedure Lone;'),
    'Lone''s hand-written block is byte-identical after --apply');
end;

// positive-control: a stale engine-owned block IS refreshed
procedure TDLV210DocApplyTest.StaleManagedBlockRefreshed;
begin
  var LBefore, LAfter, LErr, LOut: string;
  RunDocument(2, LBefore, LAfter, LErr, LOut);
  var LBlock: string:= BlockAbove(LAfter, 'function Qux(');
  Assert.IsFalse(LBlock.Contains('Calls: uDocKeep.TFoo.Lone'), 'the stale fact line is gone: ' + LBlock);
  Assert.IsTrue(LBlock.Contains('uDocKeep.TFoo.Baz'), 'the managed block now names the real callee: ' + LBlock);
  for var LKeep: string in ['Hand summary of Qux.', 'Hand param A of Qux.', 'Hand prose of Qux KEEPQUX.',
    'Hand param B after the remarks,', 'continued KEEPB.</param>'] do
    Assert.IsTrue(LBlock.Contains(LKeep), 'hand text survives: ' + LKeep + ' in ' + LBlock);
  Assert.IsTrue(LOut.Contains('nothing to document') or LOut.Contains(', 0 edit(s)'), 'the second run writes nothing: ' + LOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210DocApplyTest);

end.
