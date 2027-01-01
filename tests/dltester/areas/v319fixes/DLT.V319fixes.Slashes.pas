unit DLT.V319fixes.Slashes;

/// <summary>2.19: a command that writes a file does the same for `C:/folder/uS.pas`, `./uS.pas` and the spelling with backslashes.</summary>
/// <remarks>Category v319fixes. Needs the compiler: a file of no project is compiled by itself.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One unit in a private folder, named in three spellings.</summary>
  [TestFixture]
  [Category('v319fixes')]
  TDLV319Slashes = class
  strict private
    FFx: TC4Fx;
    function Spelled(const pName, pHow: string): string;
  public
    /// <summary>A private work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`lint X --fix --apply` writes the repair once and keeps the old text in X.bak.</summary>
    /// <param name="pHow">How the path is spelled: whole, dot or back.</param>
    /// <param name="pMore">One more option, or nothing.</param>
    [Test]
    [TestCase('whole', 'whole,')]
    [TestCase('dot', 'dot,')]
    [TestCase('back', 'back,')]
    [TestCase('whole unbuilt', 'whole,--no-compile-gate')]
    [TestCase('dot unbuilt', 'dot,--no-compile-gate')]
    procedure LintFix_IsWritten(const pHow, pMore: string);
    /// <summary>A repair that does not compile leaves the file alone. The trial copy was written over the file itself.</summary>
    /// <param name="pHow">How the path is spelled.</param>
    [Test]
    [TestCase('whole', 'whole')]
    [TestCase('dot', 'dot')]
    [TestCase('back', 'back')]
    procedure LintFix_ThatBreaksTheUnitIsNotWritten(const pHow: string);
    /// <summary>shared-unit writes the path of the project into the unit as Windows spells it.</summary>
    /// <param name="pHow">How the path is spelled.</param>
    [Test]
    [TestCase('whole', 'whole')]
    [TestCase('back', 'back')]
    procedure SharedUnit_WritesAWindowsPath(const pHow: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils;

const
  EOL = #13#10;
  SOURCE = 'uS.pas';
  PROJECT = 'P.dproj';

procedure TDLV319Slashes.Setup;
begin
  FFx := TC4Fx.Create('v319fixess');
end;

procedure TDLV319Slashes.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLV319Slashes.Spelled(const pName, pHow: string): string;
begin
  if pHow = 'dot' then
    Exit('./' + pName);
  Result := if pHow = 'whole' then FFx.P(pName).Replace('\', '/') else FFx.P(pName);
end;

procedure TDLV319Slashes.LintFix_IsWritten(const pHow, pMore: string);
const
  PAGE = 'unit uS;~interface~function Run(pN: Integer): Integer;~implementation~function Run(pN: Integer): Integer;~begin~  Result := 0;~  if pN > 1 then~%0:s' +
    '    for var I := 1 to 3 do~      if I > pN then~        Result := I~      else~        Inc(Result);~%1:send;~end.~';
begin
  var Before: string := Format(PAGE, ['', '']).Replace('~', EOL);
  FFx.Put(SOURCE, Before);
  var Args: TArray<string> := ['lint', Spelled(SOURCE, pHow), '--rule', 'missing-begin-end', '--fix', '--apply'];
  if pMore <> '' then
    Args := Args + [pMore];
  var R: TC4Res := FFx.Run(Args);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(FFx.Text(SOURCE), '  if pN > 1 then' + EOL + '  begin' + EOL, R.Out);
  Assert.AreEqual(Before, FFx.Text(SOURCE + '.bak'), 'the backup');
end;

procedure TDLV319Slashes.LintFix_ThatBreaksTheUnitIsNotWritten(const pHow: string);
const
  { the InRange of the unit has one parameter }
  PAGE = 'unit uS;~interface~function InRange(pN: Integer): Boolean;~procedure Go(var pN: Integer);~implementation~uses System.Math;~' +
    'function InRange(pN: Integer): Boolean;~begin~  Result := pN > 0;~end;~procedure Go(var pN: Integer);~begin~  if (pN >= 1) and (pN <= 9) then pN := 0;~end;~end.~';
begin
  { An ANSI letter and no line end at the end: what a rewrite of the file could change without touching the code. }
  var Before: TBytes := TEncoding.ANSI.GetBytes(PAGE.Replace('~', EOL) + EOL + '// ' + #$00E4);
  TFile.WriteAllBytes(FFx.P(SOURCE), Before);
  var R: TC4Res := FFx.Run(['lint', Spelled(SOURCE, pHow), '--rule', 'manual-inrange', '--enable', 'manual-inrange', '--fix', '--apply']);
  Assert.AreEqual<TBytes>(Before, TFile.ReadAllBytes(FFx.P(SOURCE)), 'the source, byte for byte: ' + R.Out);
  Assert.AreEqual(1, R.Code, R.Out);
  Assert.Contains(R.Out, 'REFUSED (does-not-compile): uS.pas compiles now and does not with the repairs: uS.pas(', R.Out);
  Assert.Contains(R.Out, 'Nothing was written to it.', R.Out);
  Assert.IsFalse(TFile.Exists(FFx.P(SOURCE + '.bak')), 'no backup of a file that stays');
end;

procedure TDLV319Slashes.SharedUnit_WritesAWindowsPath(const pHow: string);
begin
  FFx.Put(SOURCE, 'unit uS;~interface~implementation~end.~'.Replace('~', EOL));
  FFx.Put(PROJECT, '<Project/>');
  var R: TC4Res := FFx.Run(['shared-unit', '--in', Spelled(SOURCE, pHow), '--add-project', Spelled(PROJECT, pHow), '--apply']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(FFx.Text(SOURCE), FFx.P(PROJECT), R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV319Slashes);

end.