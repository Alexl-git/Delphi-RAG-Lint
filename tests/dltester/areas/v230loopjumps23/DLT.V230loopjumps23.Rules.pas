unit DLT.V230loopjumps23.Rules;

/// <summary>Tests of two false-positive fixes (LZ22 FP-1, FP-3, FP-4): leading guard jumps and literal-label case switches.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v230loopjumps23')]
  TDLV230LoopJumps23Test = class
  public
    /// <summary>multiple-loop-jumps: guard clauses (`if C then Continue;`) at the top of a block are not counted, in the loop body
    /// and in a nested block; two jumps after another statement, or a guard after a plain statement, are still reported.</summary>
    [Test] procedure LeadingGuardsAreNotCounted;
    /// <summary>repeated-type-switch: `case C of 'a':` over three routines is silent (Char labels); `case Obj.Kind of` with enum
    /// labels over three routines is reported at every site.</summary>
    [Test] procedure LiteralLabelSwitchIsNoTypeSwitch;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.V210ruletext.Common,
  DLT.WorkDir,
  DLT.Engine;

const
  HIT = '// HIT';

// positive-control: multiple-loop-jumps (HIT lines) next to the silent guard shapes
procedure TDLV230LoopJumps23Test.LeadingGuardsAreNotCounted;
begin
  TRuleTextFixture.Check('multiple-loop-jumps', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A, B: Boolean; L: TList);',
    'var',
    '  I: Integer;',
    'begin',
    '  for I:= 1 to 9 do',
    '  begin',
    '    if A then Continue;',
    '    if B then Continue;',
    '    Foo;',
    '  end;',
    '  for I:= 1 to 9 do',
    '  begin',
    '    if A then Continue;',
    '    if B then',
    '    begin',
    '      if A then Continue;',
    '      Foo;',
    '    end;',
    '  end;',
    '  for I:= 1 to 9 do  // HIT',
    '  begin',
    '    Foo;',
    '    if A then Continue;',
    '    if B then Break;',
    '  end;',
    '  for I:= 1 to 9 do  // HIT',
    '  begin',
    '    if A then Continue;',
    '    Foo;',
    '    if A then Continue;',
    '    if B then Break;',
    '  end;',
    'end;',
    'end.']);
end;

procedure TDLV230LoopJumps23Test.LiteralLabelSwitchIsNoTypeSwitch;
begin
  var LDir: string:= TDLWorkDir.New('v230loopjumps23');
  try
    var LLines: TArray<string>:= [
      'unit uFx;',
      'interface',
      'implementation',
      'procedure A1(C: Char; O: TObject);',
      'begin',
      '  case C of',
      '    ''a'': Foo;',
      '    #9: Bar;',
      '  end;',
      '  case O.Kind of',
      '    kA: Foo;',
      '    kB: Bar;',
      '  end;',
      'end;',
      'procedure A2(C: Char; O: TObject);',
      'begin',
      '  case C of',
      '    ''b'': Foo;',
      '  end;',
      '  case O.Kind of',
      '    kA: Foo;',
      '  end;',
      'end;',
      'procedure A3(C: Char; O: TObject);',
      'begin',
      '  case C of',
      '    ''c'': Foo;',
      '  end;',
      '  case O.Kind of',
      '    kA: Foo;',
      '  end;',
      'end;',
      'end.'];
    TFile.WriteAllText(TPath.Combine(LDir, 'uFx.pas'), string.Join(#13#10, LLines) + #13#10, TEncoding.ASCII);
    var LDb: string:= TPath.Combine(LDir, 'fx.sqlite');
    var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
    Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
    var LRun: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', LDb, '--rule', 'repeated-type-switch', '--json'], LDir);
    var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(LRun.StdOut);
    try
      Assert.IsTrue(LRoot is TJSONArray, 'lint-all --json printed an array: ' + LRun.StdOut + LRun.StdErr);
      var LLinesHit: string:= '';
      for var LItem: TJSONValue in TJSONArray(LRoot) do
        if LItem.GetValue<string>('rule', '') = 'repeated-type-switch' then LLinesHit:= LLinesHit + LItem.GetValue<Integer>('start_line', 0).ToString + ' ';
      // positive control: the enum switch (lines 10, 20, 29) is reported; the Char switch (lines 6, 17, 26) is not
      Assert.AreEqual('10 20 29 ', LLinesHit, 'repeated-type-switch lines');
    finally
      LRoot.Free;
    end;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230LoopJumps23Test);

end.
