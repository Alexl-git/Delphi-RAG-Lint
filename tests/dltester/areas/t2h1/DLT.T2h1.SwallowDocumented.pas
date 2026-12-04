unit DLT.T2h1.SwallowDocumented;

/// <summary>`try-except-swallowed` accepts a DOCUMENTED, code-free deliberate swallow (// prose and brace prose) and still fires on a bare except, on an except carrying only a `dl:ok` tool marker, and on a handler that runs code beside a trailing comment.</summary>
/// <remarks>Twin of tests\autotest\run_swallow_documented.ps1 (6 tests, same expectations). Each case is anchored to its tagged `try` line and the next `except` line, as the runner does. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_swallow_documented.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1SwallowDocumentedTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure H1SwallowDocumentedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

function ExceptLineAfter(const pLines: TArray<string>; const pTag: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pTag) then
      for var J: Integer:= I + 1 to High(pLines) do
        if pLines[J].Trim = 'except' then
          Exit(J + 1);
end;

function InList(const pList: string; pLine: Integer): Boolean;
begin
  Result:= pList.Contains(',' + IntToStr(pLine) + ',');
end;

procedure TDLT2h1SwallowDocumentedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2hswallow');
  try
    Fx.Put('SwallowDocumented.pas', 'unit SwallowDocumented;'#10#10'interface'#10#10'procedure Documented;'#10'procedure Bare;'#10 +
      'procedure MarkerOnly;'#10'procedure CodeWithComment;'#10'procedure BraceComment;'#10#10'implementation'#10#10'procedure Work;'#10 +
      'begin'#10'end;'#10#10'procedure Documented;'#10'begin'#10'  try // A1-documented'#10'    Work;'#10'  except'#10 +
      '    // Deliberately swallowed. This runs during finalization; an exception'#10 +
      '    // escaping here is worse than the work being skipped.'#10'  end;'#10'end;'#10#10 +
      'procedure Bare;'#10'begin'#10'  try // A2-bare'#10'    Work;'#10'  except'#10'  end;'#10'end;'#10#10 +
      'procedure MarkerOnly;'#10'begin'#10'  try // A3-marker'#10'    Work;'#10'  except'#10 +
      '    // dl:ok try-except-swallowed@0badc0de -- reviewed'#10'  end;'#10'end;'#10#10 +
      'procedure CodeWithComment;'#10'begin'#10'  try // A4-code'#10'    Work;'#10'  except'#10'    Work; // retry once, best effort'#10 +
      '  end;'#10'end;'#10#10'procedure BraceComment;'#10'begin'#10'  try // A5-brace'#10'    Work;'#10'  except'#10 +
      '    { Swallowed on purpose: the caller polls for the result instead. }'#10'  end;'#10'end;'#10#10'end.'#10);
    var Src: TArray<string>:= Fx.Text('SwallowDocumented.pas').Replace(#13, '').Split([#10]);
    var LnDoc: Integer:= ExceptLineAfter(Src, 'A1-documented');
    var LnBare: Integer:= ExceptLineAfter(Src, 'A2-bare');
    var LnMarker: Integer:= ExceptLineAfter(Src, 'A3-marker');
    var LnCode: Integer:= ExceptLineAfter(Src, 'A4-code');
    var LnBrace: Integer:= ExceptLineAfter(Src, 'A5-brace');
    FRec.Add('located', (LnDoc > 0) and (LnBare > 0) and (LnMarker > 0) and (LnCode > 0) and (LnBrace > 0), 'a fixture case was not found');
    Fx.OutOnly:= True;
    var R: TC4Res:= Fx.Run(['lint', Fx.P('SwallowDocumented.pas')]);
    var Fired: string:= ',';
    for var L: string in R.Out.Split([#10]) do
    begin
      var M: TMatch:= TRegEx.Match(L, ':(\d+):\d+\s+\[\w+\]\s+try-except-swallowed:');
      if M.Success then
        Fired:= Fired + M.Groups[1].Value + ',';
    end;
    FRec.Add('doc_slash', not InList(Fired, LnDoc), 'documented // swallow reported at line ' + IntToStr(LnDoc) + '; fired ' + Fired);
    FRec.Add('doc_brace', not InList(Fired, LnBrace), 'documented brace swallow reported at line ' + IntToStr(LnBrace) + '; fired ' + Fired);
    FRec.Add('bare', InList(Fired, LnBare), 'bare except at line ' + IntToStr(LnBare) + ' not reported; fired ' + Fired);
    FRec.Add('marker', InList(Fired, LnMarker), 'dl:ok marker counted as documentation at line ' + IntToStr(LnMarker) + '; fired ' + Fired);
    FRec.Add('code', InList(Fired, LnCode), 'handler with code at line ' + IntToStr(LnCode) + ' not reported; fired ' + Fired);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1SwallowDocumentedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1SwallowDocumentedTest.H1SwallowDocumentedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1SwallowDocumentedCheck', ['located', 'doc_slash', 'doc_brace', 'bare', 'marker', 'code']);
  TDUnitX.RegisterTestFixture(TDLT2h1SwallowDocumentedTest);

end.
