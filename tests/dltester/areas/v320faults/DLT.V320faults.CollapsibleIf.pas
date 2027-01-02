unit DLT.V320faults.CollapsibleIf;

/// <summary>2.20: collapsible-if sees two ifs in the last arm of a case with an else part.</summary>
/// <remarks>The grammar gives that else to the inner if (DRagLint.Analysis.Cfg.IsElseOfCase). Category v320faults.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One unit with one routine; the rule is switched on.</summary>
  [TestFixture]
  [Category('v320faults')]
  TDLV320CollapsibleIf = class
  strict private
    FFx: TC4Fx;
  public
    /// <summary>A private work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The finding, and the text after `--fix --apply`.</summary>
    /// <param name="pBody">The statements of the routine; `~` is a line break.</param>
    /// <param name="pFound">How often the rule reports: 0 or 1.</param>
    /// <param name="pAfter">The statements after the fix; empty = the unit stays as it is.</param>
    [Test]
    [TestCase('else of a case', 'case pN of~1: if pA then if pB then Foo(1);~else Foo(2);~end;|1|', '|')]
    [TestCase('block in the arm', 'case pN of~1: if pA then if pB then begin Foo(1); Foo(3); end;~else Foo(2);~end;|1|', '|')]
    [TestCase('else of an except part', 'try Foo(1);~except~on E: Exception do if pA then if pB then Foo(1);~else Foo(2);~end;|1|', '|')]
    [TestCase('else of the inner if', 'if pA then if pB then Foo(1) else Foo(2);|0|', '|')]
    [TestCase('else of the inner if in an arm', 'case pN of~1: if pA then if pB then Foo(1) else Foo(2);~end;|0|', '|')]
    [TestCase('two statements', 'case pN of~1: if pA then begin if pB then Foo(1); Foo(3); end;~else Foo(2);~end;|0|', '|')]
    [TestCase('no else', 'if pA then if pB then Foo(1);|1|if (pA) and (pB) then Foo(1);', '|')]
    procedure Reported(const pBody: string; pFound: Integer; const pAfter: string);
  end;

implementation

uses
  System.SysUtils;

const
  EOL = #13#10;
  SOURCE = 'uS.pas';
  RULE = 'collapsible-if';
  UNIT_TEXT = 'unit uS;~interface~uses System.SysUtils;~procedure Run(pN: Integer; pA, pB: Boolean);~implementation~procedure Foo(pN: Integer);~begin~  Writeln(pN);~end;~' +
    'procedure Run(pN: Integer; pA, pB: Boolean);~begin~%s~end;~end.~';

function Page(const pBody: string): string;
begin
  Result := Format(UNIT_TEXT, [pBody]).Replace('~', EOL);
end;

procedure TDLV320CollapsibleIf.Setup;
begin
  FFx := TC4Fx.Create('v320collapse');
end;

procedure TDLV320CollapsibleIf.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV320CollapsibleIf.Reported(const pBody: string; pFound: Integer; const pAfter: string);
begin
  FFx.Put(SOURCE, Page(pBody));
  var R: TC4Res := FFx.Run(['lint', SOURCE, '--rule', RULE, '--enable', RULE, '--json']);
  Assert.AreEqual<Integer>(pFound, Length(R.Out.Split(['"' + RULE + '"'])) - 1, R.Out);
  R := FFx.Run(['lint', SOURCE, '--rule', RULE, '--enable', RULE, '--fix', '--apply']);
  Assert.AreEqual(Page(if pAfter = '' then pBody else pAfter), FFx.Text(SOURCE), R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320CollapsibleIf);

end.
