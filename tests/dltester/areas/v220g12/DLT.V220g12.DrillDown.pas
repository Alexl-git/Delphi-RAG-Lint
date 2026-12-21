unit DLT.V220g12.DrillDown;

/// <summary>`graph --format html --interactive` symbol drill-down (G12): every unit of a unit-level page carries its classes,
/// routines and call edges in its own data element, laid out at export time; --symbol-budget caps the bytes they take.</summary>
/// <remarks>The project: U1 (interface IBeta, class TAlpha with Run and Stop, routine Helper; Run calls Stop and Helper, Helper
/// calls U2.PB), U2 (routine PB), U3 (one routine: no sub-layout), U4 (eighty routines: the biggest detail). Category v220g12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The per-unit symbol detail of the interactive graph page.</summary>
  [TestFixture]
  [Category('v220g12')]
  TDLV220G12Test = class
  strict private
    FFx: TT4e7Fx;
    function Page(const pFile: string; const pExtra: array of string; out pOut: string): string;
    class function Detail(const pHtml, pUnit: string): string; static;
  public
    /// <summary>Writes the project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The detail of U1 holds every class, interface and routine, its two call edges and the call out to U2.PB;
    /// the page still names no network address.</summary>
    [Test] procedure DetailHoldsEverySymbolOfTheUnit;
    /// <summary>A unit with one symbol has a detail without a sub-layout; U1 has one.</summary>
    [Test] procedure OneSymbolUnitHasNoSubLayout;
    /// <summary>Two runs with drill-down write the same bytes.</summary>
    [Test] procedure RerunsAreByteEqual;
    /// <summary>--symbol-budget 3 (KB) leaves out the units whose detail does not fit and says so on the page and on stderr;
    /// the default budget keeps all of them and says nothing; 0 writes no detail.</summary>
    [Test] procedure SymbolBudgetCapsTheDetail;
    /// <summary>--symbol-budget takes 0 or more and needs --interactive; --help lists it.</summary>
    [Test] procedure UsageErrorsAndHelp;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c4.Common;

const
  BIG_ROUTINES = 80;
  DETAIL_OPEN = '<script type="application/json" class="dl-unit" data-unit="';
  DETAIL_CLOSE = '</script>';

procedure TDLV220G12Test.Setup;
begin
  FFx:= TT4e7Fx.Create('v220g12');
  FFx.Put('src\U1.pas', 'unit U1;'#10'interface'#10'uses U2;'#10'type'#10'  IBeta = interface'#10'    procedure Ping;'#10'  end;'#10 +
    '  TAlpha = class'#10'  public'#10'    procedure Run;'#10'    procedure Stop;'#10'  end;'#10'procedure Helper;'#10 +
    'implementation'#10'procedure Helper;'#10'begin'#10'  PB;'#10'end;'#10 +
    'procedure TAlpha.Run;'#10'begin'#10'  Stop;'#10'  Helper;'#10'end;'#10'procedure TAlpha.Stop;'#10'begin'#10'end;'#10'end.'#10);
  FFx.Put('src\U2.pas', 'unit U2;'#10'interface'#10'procedure PB;'#10'implementation'#10'procedure PB;'#10'begin'#10'end;'#10'end.'#10);
  FFx.Put('src\U3.pas', 'unit U3;'#10'interface'#10'uses U2;'#10'procedure Solo;'#10'implementation'#10'procedure Solo;'#10'begin'#10'  PB;'#10'end;'#10'end.'#10);
  var Decl, Body: TArray<string>;
  for var I:= 1 to BIG_ROUTINES do
  begin
    Decl:= Decl + [Format('procedure Routine%.2d;'#10, [I])];
    Body:= Body + [Format('procedure Routine%.2d;'#10'begin'#10'end;'#10, [I])];
  end;
  FFx.Put('src\U4.pas', 'unit U4;'#10'interface'#10'uses U3;'#10 + string.Join('', Decl) + 'implementation'#10 + string.Join('', Body) + 'end.'#10);
  FFx.Put('src\App.dpr', 'program App;'#10'uses'#10'  U1 in ''U1.pas'','#10'  U2 in ''U2.pas'','#10'  U3 in ''U3.pas'','#10 +
    '  U4 in ''U4.pas'';'#10'begin'#10'end.'#10);
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV220G12Test.TearDown;
begin
  FFx.Free;
end;

{ the page `graph --format html --interactive --output pFile` plus pExtra writes (exit 0 expected); pOut = what the run printed }
function TDLV220G12Test.Page(const pFile: string; const pExtra: array of string; out pOut: string): string;
begin
  var Args: TArray<string>:= ['graph', '--db', FFx.Db, '--format', 'html', '--interactive', '--output', FFx.P(pFile)];
  for var Extra in pExtra do Args:= Args + [Extra];
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, string.Join(' ', Args) + ': ' + R.Out);
  pOut:= R.Out;
  Result:= TFile.ReadAllText(FFx.P(pFile), TEncoding.UTF8);
end;

{ the text of the detail element of unit pUnit; '' when the page has none }
class function TDLV220G12Test.Detail(const pHtml, pUnit: string): string;
begin
  var Start: Integer:= pHtml.IndexOf(DETAIL_OPEN + pUnit + '"');
  if Start < 0 then Exit('');
  var Stop: Integer:= pHtml.IndexOf(DETAIL_CLOSE, Start);
  Result:= pHtml.Substring(Start, Stop - Start);
end;

procedure TDLV220G12Test.DetailHoldsEverySymbolOfTheUnit;
begin
  var Printed: string;
  var Html: string:= Page('page.html', [], Printed);
  var U1: string:= Detail(Html, 'U1');
  Assert.IsTrue(U1 <> '', 'U1 has a detail element');
  for var Symbol in ['"id":"IBeta"', '"id":"TAlpha"', '"id":"TAlpha.Run"', '"id":"TAlpha.Stop"', '"id":"Helper"'] do
    Assert.Contains(U1, Symbol, 'symbol ' + Symbol);
  Assert.Contains(U1, '"kind":"interface"', 'IBeta is an interface');
  Assert.Contains(U1, '"kind":"class"', 'TAlpha is a class');
  Assert.Contains(U1, '"callEdges":2', 'Run calls Stop and Helper');
  Assert.Contains(U1, '"U2.PB"', 'Helper calls out to U2.PB');
  Assert.Contains(Detail(Html, 'U2'), '"U1.Helper"', 'U2 sees the call in from U1.Helper');
  Assert.IsFalse(Detail(Html, 'U2').Contains('"id":"Helper"'), 'control: U2 holds only its own symbols');
  for var I:= 1 to BIG_ROUTINES do
    Assert.Contains(Detail(Html, 'U4'), Format('"id":"Routine%.2d"', [I]), 'U4 routine ' + IntToStr(I));
  for var Banned in ['http://', 'https://', '<script src', '<link', 'url(', '@import'] do
    Assert.IsFalse(Html.Contains(Banned), 'network reference ' + Banned);
end;

procedure TDLV220G12Test.OneSymbolUnitHasNoSubLayout;
begin
  var Printed: string;
  var Html: string:= Page('page.html', [], Printed);
  var U3: string:= Detail(Html, 'U3');
  Assert.Contains(U3, '"id":"Solo"', 'U3 lists its routine');
  Assert.Contains(U3, '"layout":false', 'one symbol: no sub-layout');
  Assert.Contains(Detail(Html, 'U1'), '"layout":true', 'control: U1 is laid out');
end;

procedure TDLV220G12Test.RerunsAreByteEqual;
begin
  var Printed: string;
  Page('one.html', [], Printed);
  Page('two.html', [], Printed);
  var One: TBytes:= TFile.ReadAllBytes(FFx.P('one.html'));
  var Two: TBytes:= TFile.ReadAllBytes(FFx.P('two.html'));
  Assert.AreEqual(Length(One), Length(Two), 'size');
  Assert.IsTrue(CompareMem(@One[0], @Two[0], Length(One)), 'bytes');
  Assert.Contains(TEncoding.UTF8.GetString(One), DETAIL_OPEN, 'control: the compared page has drill-down data');
end;

procedure TDLV220G12Test.SymbolBudgetCapsTheDetail;
begin
  var Printed: string;
  var Capped: string:= Page('capped.html', ['--symbol-budget', '3'], Printed);
  Assert.AreEqual('', Detail(Capped, 'U4'), 'U4 (about 6 KB) does not fit in 3 KB');
  Assert.IsTrue(Detail(Capped, 'U3') <> '', 'U3 still fits');
  Assert.Contains(Capped, 'symbol budget', 'the page says why a unit has no detail');
  Assert.Contains(Printed, '--symbol-budget', 'stderr names the flag');
  var Full: string:= Page('full.html', [], Printed);
  Assert.IsTrue(Detail(Full, 'U4') <> '', 'control: the default budget keeps U4');
  Assert.IsFalse(Full.Contains('symbol budget'), 'control: no budget notice');
  Assert.IsFalse(Printed.Contains('--symbol-budget'), 'control: nothing on stderr');
  var Off: string:= Page('off.html', ['--symbol-budget', '0'], Printed);
  Assert.IsFalse(Off.Contains(DETAIL_OPEN), '0 writes no detail');
end;

procedure TDLV220G12Test.UsageErrorsAndHelp;
begin
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'html', '--interactive', '--symbol-budget', '-1']).Code, 'negative');
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'html', '--interactive', '--symbol-budget', 'x']).Code, 'no number');
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'html', '--symbol-budget', '5']).Code, 'needs --interactive');
  Assert.Contains(FFx.Run(['--help']).Out, '--symbol-budget <KB>');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220G12Test);

end.
