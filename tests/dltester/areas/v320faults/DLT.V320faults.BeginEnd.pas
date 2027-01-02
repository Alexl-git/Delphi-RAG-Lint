unit DLT.V320faults.BeginEnd;

/// <summary>2.20: the fix of missing-begin-end leaves a body alone whose end stands inside a conditional block.</summary>
/// <remarks>The line held the whole block, the body only one branch of it: the `end` was lost for the other branch, and a project for another
/// platform no longer compiled (GpStuff.pas of OmniThreadLibrary, bodies = all). Category v320faults.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One unit with one routine; the rule is switched on for every body.</summary>
  [TestFixture]
  [Category('v320faults')]
  TDLV320BeginEnd = class
  strict private
    FFx: TC4Fx;
  public
    /// <summary>A private work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The statements after `--fix --apply`.</summary>
    /// <param name="pBody">The statements of the routine; `~` is a line break.</param>
    /// <param name="pAfter">The statements after the fix; empty = the unit stays as it is.</param>
    [Test]
    [TestCase('end in a branch', '  while pN < 5 do~    {$IFDEF NOT_SET}Foo(2);{$ELSE}Foo(1);{$ENDIF}~  Foo(3);|', '|')]
    [TestCase('other branch behind', '  while pN < 5 do~    {$IFNDEF NOT_SET}Foo(1);{$ELSE}Foo(2);{$ENDIF}~  Foo(3);|', '|')]
    [TestCase('assembler behind', '  while pN < 5 do~    {$IFNDEF NOT_SET}Foo(1);{$ELSE}asm nop; end;{$ENDIF ~NOT_SET}~  Foo(3);|', '|')]
    [TestCase('body begins in a branch', '  if pN > 0 then {$IFNDEF NOT_SET}while pN < 5 do Foo(1);{$ELSE}Foo(2);{$ENDIF}~  Foo(3);|', '|')]
    [TestCase('block inside the body', '  while pN < 5 do~    Foo({$IFDEF NOT_SET}1{$ELSE}2{$ENDIF});~  Foo(3);|  while pN < 5 do~  begin~    Foo({$IFDEF NOT_SET}1{$ELSE}2{$ENDIF});~  end;~  Foo(3);', '|')]
    [TestCase('no directive', '  while pN < 5 do~    Foo(1);~  Foo(3);|  while pN < 5 do~  begin~    Foo(1);~  end;~  Foo(3);', '|')]
    procedure Fixed(const pBody, pAfter: string);
  end;

implementation

uses
  System.SysUtils;

const
  EOL = #13#10;
  SOURCE = 'uS.pas';
  RULE = 'missing-begin-end';
  UNIT_TEXT = 'unit uS;~interface~procedure Run(pN: Integer);~implementation~procedure Foo(pN: Integer);~begin~  Writeln(pN);~end;~procedure Run(pN: Integer);~begin~%s~end;~end.~';

function Page(const pBody: string): string;
begin
  Result := Format(UNIT_TEXT, [pBody]).Replace('~NOT_SET}', #1).Replace('~', EOL).Replace(#1, '~NOT_SET}');
end;

procedure TDLV320BeginEnd.Setup;
begin
  FFx := TC4Fx.Create('v320beginend');
end;

procedure TDLV320BeginEnd.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV320BeginEnd.Fixed(const pBody, pAfter: string);
begin
  FFx.Put(SOURCE, Page(pBody));
  FFx.Put('drag-lint-lint.json', '{"params":{"missing-begin-end":{"bodies":"all"}}}');
  var R: TC4Res := FFx.Run(['lint', SOURCE, '--rule', RULE, '--enable', RULE, '--fix', '--apply']);
  Assert.AreEqual(Page(if pAfter = '' then pBody else pAfter), FFx.Text(SOURCE), R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320BeginEnd);

end.
